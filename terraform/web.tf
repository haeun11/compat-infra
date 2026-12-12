# ── web (FastAPI 궁합 API) ────────────────────────────────────
locals {
  web_port = 8000

  # web-1 = .10, web-2 = .11, (S2 스케일아웃) web-3 = .12
  web_ips = [for i in range(var.web_count) : cidrhost(var.network_cidr, var.web_ip_start + i)]

  # VM에 그대로 올릴 앱 파일. app/ 폴더가 원본이고 여기서는 읽기만 한다.
  app_files = ["main.py", "saju.py", "storage.py", "requirements.txt"]

  web_user_data = [for i in range(var.web_count) : templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "web"
    packages                  = ["python3-venv", "curl", "ufw", "prometheus-node-exporter"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
    private_files             = ["/etc/compat.env"]
    files = merge(
      { for f in local.app_files : "/opt/compat/${f}" => file("${path.module}/../app/${f}") },
      {
        "/etc/compat.env" = templatefile("${path.module}/templates/compat.env.tftpl", {
          server_name    = "web-${i + 1}"
          redis_host     = local.cache_ip
          redis_password = var.redis_password
          db_host        = local.db_ip
          db_password    = var.db_password
        })
        "/etc/systemd/system/compat.service" = templatefile("${path.module}/templates/compat.service.tftpl", {
          port = local.web_port
        })
      }
    )
    # 앱 포트는 lb 2대와 monitor(서비스 점검)에서만 받는다.
    commands = concat(
      local.ufw_base,
      [for ip in concat(local.lb_ip_slots, [local.monitor_ip]) : "ufw allow from ${ip} to any port ${local.web_port} proto tcp"],
      ["ufw --force enable"],
      [
        "useradd --system --no-create-home --shell /usr/sbin/nologin compat",
        "python3 -m venv /opt/compat/venv",
        "/opt/compat/venv/bin/pip install --no-cache-dir -r /opt/compat/requirements.txt",
        "systemctl daemon-reload",
        "systemctl enable --now compat",
      ],
    )
  })]
}

# cloud-init은 VM이 처음 켜질 때 한 번만 실행된다. 내용이 바뀌면 VM을 새로 만들어야 반영되므로,
# 내용의 해시가 바뀔 때 해당 VM을 교체하도록 신호를 준다.
resource "terraform_data" "web_config" {
  count = var.web_count
  input = sha256(local.web_user_data[count.index])
}

resource "cloudstack_instance" "web" {
  count            = var.web_count
  name             = "web-${count.index + 1}-${var.name_prefix}"
  display_name     = "web-${count.index + 1}-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = cloudstack_network.main.id
  ip_address       = local.web_ips[count.index]
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true
  user_data        = local.web_user_data[count.index]

  # Egress가 먼저 열려야 cloud-init의 apt·pip 설치가 성공한다.
  depends_on = [cloudstack_egress_firewall.main]

  lifecycle {
    replace_triggered_by = [terraform_data.web_config[count.index]]
  }
}
