# ── 격리 네트워크 ─────────────────────────────────────────────
# 모든 VM을 이 네트워크 하나에 둔다 (SPEC §5).
# 첫 VM이 배포되면 CloudStack이 가상 라우터(공용 IP·NAT·방화벽·게이트웨이)를 자동으로 띄운다.
resource "cloudstack_network" "main" {
  name             = "net-${var.name_prefix}"
  display_text     = "net-${var.name_prefix}"
  cidr             = var.network_cidr
  gateway          = var.network_gateway
  network_offering = data.cloudstack_network_offering.isolated.id
  zone             = data.cloudstack_zone.dku.name
}

# ── Egress(아웃바운드) ────────────────────────────────────────
# 격리 네트워크는 기본 정책이 Deny다. 이 규칙이 없으면 apt·pip 설치가 안 된다.
# W1 실습과 같이 필요한 4줄만 연다. 목적지는 제한하지 않는다 (보안 강화는 W7 범위, 리포트에 사유 기록).
resource "cloudstack_egress_firewall" "main" {
  network_id = cloudstack_network.main.id

  rule {
    cidr_list = [var.network_cidr]
    protocol  = "udp"
    ports     = ["53"] # DNS
  }

  rule {
    cidr_list = [var.network_cidr]
    protocol  = "tcp"
    ports     = ["80", "443"] # HTTP·HTTPS (apt, pip, curl)
  }

  rule {
    cidr_list = [var.network_cidr]
    protocol  = "icmp"
    icmp_type = -1
    icmp_code = -1
  }
}

# ── 공용 IP ───────────────────────────────────────────────────
# LB 전용 공용 IP. 바깥에서 들어오는 길은 이 IP 하나뿐이다.
resource "cloudstack_ipaddress" "lb" {
  network_id = cloudstack_network.main.id
  zone       = data.cloudstack_zone.dku.name
}

# ── 포트포워딩 (공용 IP:포트 → VM:포트) ───────────────────────
# 관리용 SSH만 연다. LB마다 포트가 다르다 (2220 → lb-1, 2221 → lb-2).
resource "cloudstack_port_forward" "lb" {
  ip_address_id = cloudstack_ipaddress.lb.id

  dynamic "forward" {
    for_each = cloudstack_instance.lb[*].id
    content {
      protocol           = "tcp"
      public_port        = var.lb_ssh_public_port + forward.key
      private_port       = 22
      virtual_machine_id = forward.value
    }
  }
}

# ── 서비스 입구 (공용 IP:80 → LB 2대) ─────────────────────────
# 포트포워딩은 VM 한 대에만 연결된다. LB 2대로 나누려면 가상 라우터의 로드밸런서 규칙을 쓴다.
resource "cloudstack_loadbalancer_rule" "http" {
  name          = "http-${var.name_prefix}"
  description   = "service port 80 to lb VMs"
  ip_address_id = cloudstack_ipaddress.lb.id
  network_id    = cloudstack_network.main.id
  algorithm     = "roundrobin"
  protocol      = "tcp"
  public_port   = 80
  private_port  = 80
  member_ids    = cloudstack_instance.lb[*].id

  # 같은 공용 IP의 80번 포트포워딩이 먼저 지워져야 이 규칙을 만들 수 있다.
  depends_on = [cloudstack_port_forward.lb]

  # LB VM이 새로 만들어지면 이 규칙도 새로 만든다. 이미 지워진 VM을 규칙에서 빼려다 오류가 나는 일을 피한다.
  lifecycle {
    replace_triggered_by = [cloudstack_instance.lb]
  }
}

# ── 인바운드 방화벽 ───────────────────────────────────────────
# 포트포워딩만으로는 들어오지 않는다. 방화벽에서 출처 CIDR을 허용해야 한다.
# 서비스(80)도 SSH도 VPN을 거친 접속(var.vpn_cidr)만 받는다 (SPEC §5: 업장 클라이언트는 VPN 내부).
resource "cloudstack_firewall" "lb" {
  ip_address_id = cloudstack_ipaddress.lb.id

  rule {
    cidr_list = [var.vpn_cidr]
    protocol  = "tcp"
    ports     = concat(["80"], [for i in range(var.lb_count) : tostring(var.lb_ssh_public_port + i)])
  }
}
