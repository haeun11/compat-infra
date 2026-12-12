# ── cache (Redis) · db (MariaDB) ──────────────────────────────
# 두 서버는 밖에서 들어올 길이 없고, 내부에서도 web 서버만 쓸 수 있다 (SPEC §5).
locals {
  cache_ip = cidrhost(var.network_cidr, var.cache_ip_host)
  db_ip    = cidrhost(var.network_cidr, var.db_ip_host)

  # web-3(S2 스케일아웃) 자리까지 미리 허용한다. web_count에 맞추면 web을 늘릴 때
  # cache·db의 설정이 바뀌어 VM이 교체되고, 캐시와 조회 기록이 사라진다.
  web_ip_slots = [for i in range(3) : cidrhost(var.network_cidr, var.web_ip_start + i)]
  lb_ip_slots  = [for i in range(2) : cidrhost(var.network_cidr, var.lb_ip_start + i)]

  # 서버 내부 방화벽(ufw). 기본은 모두 막고 필요한 문만 연다.
  # 22: lb를 거친 관리 접속 / 9100: 서버 상태 수집(node_exporter), 내부 네트워크에서만
  ufw_base = concat(
    ["ufw default deny incoming", "ufw default allow outgoing"],
    [for ip in local.lb_ip_slots : "ufw allow from ${ip} to any port 22 proto tcp"],
    ["ufw allow from ${var.network_cidr} to any port 9100 proto tcp"],
  )

  cache_user_data = templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "cache"
    packages                  = ["redis-server", "ufw", "prometheus-node-exporter"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
    private_files             = ["/etc/redis/compat.conf"]
    files = {
      "/etc/redis/compat.conf" = templatefile("${path.module}/templates/redis.conf.tftpl", {
        redis_password = var.redis_password
      })
    }
    commands = concat(
      local.ufw_base,
      [for ip in local.web_ip_slots : "ufw allow from ${ip} to any port 6379 proto tcp"],
      [
        "ufw --force enable",
        "chown redis:redis /etc/redis/compat.conf",
        "echo 'include /etc/redis/compat.conf' >> /etc/redis/redis.conf",
        "systemctl enable redis-server",
        "systemctl restart redis-server",
      ],
    )
  })

  db_user_data = templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "db"
    packages                  = ["mariadb-server", "ufw", "prometheus-node-exporter"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
    private_files             = ["/opt/compat/init.sql"]
    files = {
      "/etc/mysql/mariadb.conf.d/99-compat.cnf" = file("${path.module}/templates/mariadb.cnf")
      "/opt/compat/init.sql" = templatefile("${path.module}/templates/init.sql.tftpl", {
        db_password = var.db_password
        web_ips     = local.web_ip_slots
        schema      = file("${path.module}/../app/schema.sql")
      })
    }
    commands = concat(
      local.ufw_base,
      [for ip in local.web_ip_slots : "ufw allow from ${ip} to any port 3306 proto tcp"],
      [
        "ufw --force enable",
        "systemctl enable mariadb",
        "systemctl restart mariadb",
        "mariadb < /opt/compat/init.sql",
      ],
    )
  })
}

# web.tf의 web_config와 같은 이유: 설정이 바뀌면 VM을 새로 만든다.
resource "terraform_data" "cache_config" {
  input = sha256(local.cache_user_data)
}

resource "terraform_data" "db_config" {
  input = sha256(local.db_user_data)
}

resource "cloudstack_instance" "cache" {
  name             = "cache-1-${var.name_prefix}"
  display_name     = "cache-1-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = cloudstack_network.main.id
  ip_address       = local.cache_ip
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true
  user_data        = local.cache_user_data

  depends_on = [cloudstack_egress_firewall.main]

  lifecycle {
    replace_triggered_by = [terraform_data.cache_config]
  }
}

# 주의: 조회 기록이 이 VM의 디스크에 있다. 교체되면 기록도 사라지므로 plan에 db 교체가 보이면 먼저 백업한다.
resource "cloudstack_instance" "db" {
  name             = "db-1-${var.name_prefix}"
  display_name     = "db-1-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = cloudstack_network.main.id
  ip_address       = local.db_ip
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true
  user_data        = local.db_user_data

  depends_on = [cloudstack_egress_firewall.main]

  lifecycle {
    replace_triggered_by = [terraform_data.db_config]
  }
}
