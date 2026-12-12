# ── monitor (Prometheus · Grafana) ────────────────────────────
# 다른 서버가 멈춰도 관측할 수 있도록 전용 서버에 둔다 (W6: lb에 함께 두면 lb와 같이 죽는다).
locals {
  monitor_ip = cidrhost(var.network_cidr, var.monitor_ip_host)

  web_slot_names = { for i, ip in local.web_ip_slots : "web-${i + 1}" => ip }
  lb_slot_names  = { for i, ip in local.lb_ip_slots : "lb-${i + 1}" => ip }
  web_probes     = { for name, ip in local.web_slot_names : name => "http://${ip}:${local.web_port}/health" }

  monitor_user_data = templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "monitor"
    packages                  = ["prometheus", "prometheus-node-exporter", "prometheus-blackbox-exporter", "ufw", "wget"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
    private_files             = []
    # 패키지가 만드는 설정 파일과 겹치지 않게 /opt/monitor에 두고, 설치가 끝난 뒤 복사한다.
    files = {
      "/opt/monitor/prometheus.yml" = templatefile("${path.module}/templates/monitor/prometheus.yml.tftpl", {
        nodes = merge(local.lb_slot_names, local.web_slot_names, {
          "cache"   = local.cache_ip
          "db"      = local.db_ip
          "monitor" = "localhost"
        })
        web_probes = local.web_probes
        probes     = merge(local.web_probes, { for name, ip in local.lb_slot_names : name => "http://${ip}/health" })
      })
      "/opt/monitor/rules.yml"              = file("${path.module}/templates/monitor/rules.yml")
      "/opt/monitor/blackbox.yml"           = file("${path.module}/templates/monitor/blackbox.yml")
      "/opt/monitor/datasource.yml"         = file("${path.module}/templates/monitor/datasource.yml")
      "/opt/monitor/dashboards.yml"         = file("${path.module}/templates/monitor/dashboards.yml")
      "/opt/monitor/dashboards/compat.json" = file("${path.module}/templates/monitor/dashboard.json")
      "/opt/monitor/grafana.env"            = file("${path.module}/templates/monitor/grafana.env")
    }
    commands = concat(
      ["ufw default deny incoming", "ufw default allow outgoing"],
      [for ip in local.lb_ip_slots : "ufw allow from ${ip} to any port 22 proto tcp"],
      [
        "ufw --force enable",
        # Prometheus: 화면(9090)은 서버 안에서만 열고 7일치를 보관한다
        "install -D -m 644 /opt/monitor/rules.yml /etc/prometheus/rules/compat.yml",
        "cp /opt/monitor/prometheus.yml /opt/monitor/blackbox.yml /etc/prometheus/",
        "echo 'ARGS=\"--web.listen-address=127.0.0.1:9090 --storage.tsdb.retention.time=7d\"' > /etc/default/prometheus",
        "promtool check config /etc/prometheus/prometheus.yml",
        "systemctl restart prometheus prometheus-blackbox-exporter",
        # Grafana: Ubuntu 저장소에 없어 공식 저장소를 추가한다 (W6 A5)
        "install -d /etc/apt/keyrings",
        "wget -q -O /etc/apt/keyrings/grafana.asc https://apt.grafana.com/gpg-full.key",
        "echo 'deb [signed-by=/etc/apt/keyrings/grafana.asc] https://apt.grafana.com stable main' > /etc/apt/sources.list.d/grafana.list",
        "apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y grafana",
        "cp /opt/monitor/datasource.yml /etc/grafana/provisioning/datasources/compat.yml",
        "cp /opt/monitor/dashboards.yml /etc/grafana/provisioning/dashboards/compat.yml",
        "cat /opt/monitor/grafana.env >> /etc/default/grafana-server",
        # 기본 계정 admin/admin이 남지 않게 아무도 모르는 무작위 비밀번호를 넣는다
        "echo \"GF_SECURITY_ADMIN_PASSWORD=$(openssl rand -hex 16)\" >> /etc/default/grafana-server",
        "systemctl daemon-reload",
        "systemctl enable --now grafana-server",
      ],
    )
  })
}

resource "terraform_data" "monitor_config" {
  input = sha256(local.monitor_user_data)
}

resource "cloudstack_instance" "monitor" {
  name             = "monitor-1-${var.name_prefix}"
  display_name     = "monitor-1-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = cloudstack_network.main.id
  ip_address       = local.monitor_ip
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true
  user_data        = local.monitor_user_data

  depends_on = [cloudstack_egress_firewall.main]

  lifecycle {
    replace_triggered_by = [terraform_data.monitor_config]
  }
}
