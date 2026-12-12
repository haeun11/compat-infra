# ── LB (Nginx) 2대 ────────────────────────────────────────────
# 두 대가 똑같은 설정으로 동시에 일한다. 들어온 요청을 web 서버들에 번갈아 나눠 보낸다 (templates/lb.conf.tftpl).
locals {
  # lb-1 = .20, lb-2 = .21
  lb_ips = [for i in range(var.lb_count) : cidrhost(var.network_cidr, var.lb_ip_start + i)]

  lb_user_data = templatefile("${path.module}/templates/cloud-init.tftpl", {
    role                      = "lb"
    packages                  = ["nginx", "curl", "ufw", "prometheus-node-exporter"]
    vm_password               = var.vm_password
    extra_ssh_authorized_keys = var.extra_ssh_authorized_keys
    private_files             = []
    files = {
      "/etc/nginx/conf.d/lb.conf" = templatefile("${path.module}/templates/lb.conf.tftpl", {
        web_ips  = local.web_ips
        web_port = local.web_port
      })
    }
    # SSH는 VPN 접속 주소에서, 80은 가상 라우터(로드밸런서 규칙)와 monitor(서비스 점검)에서만 받는다.
    commands = [
      "ufw default deny incoming",
      "ufw default allow outgoing",
      "ufw allow from ${var.vpn_cidr} to any port 22 proto tcp",
      "ufw allow from ${var.network_gateway} to any port 80 proto tcp",
      "ufw allow from ${local.monitor_ip} to any port 80 proto tcp",
      "ufw allow from ${var.network_cidr} to any port 9100 proto tcp",
      "ufw --force enable",
      "rm -f /etc/nginx/sites-enabled/default",
      "nginx -t && systemctl restart nginx",
    ]
  })
}

# web.tf의 web_config와 같은 이유: 설정이 바뀌면 LB VM을 새로 만든다.
resource "terraform_data" "lb_config" {
  input = sha256(local.lb_user_data)
}

# 1대일 때 만든 lb를 lb[0]으로 이어서 쓴다 (지우고 다시 만들지 않는다).
moved {
  from = cloudstack_instance.lb
  to   = cloudstack_instance.lb[0]
}

resource "cloudstack_instance" "lb" {
  count            = var.lb_count
  name             = "lb-${count.index + 1}-${var.name_prefix}"
  display_name     = "lb-${count.index + 1}-${var.name_prefix}"
  service_offering = data.cloudstack_service_offering.small.id
  network_id       = cloudstack_network.main.id
  ip_address       = local.lb_ips[count.index]
  template         = data.cloudstack_template.ubuntu.id
  zone             = data.cloudstack_zone.dku.name
  root_disk_size   = 20
  expunge          = true
  user_data        = local.lb_user_data

  # Egress가 먼저 열려야 cloud-init의 패키지 설치가 성공한다.
  depends_on = [cloudstack_egress_firewall.main]

  lifecycle {
    replace_triggered_by = [terraform_data.lb_config]
  }
}
