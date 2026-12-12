output "zone_id" {
  value = data.cloudstack_zone.dku.id
}

output "template_id" {
  value = data.cloudstack_template.ubuntu.id
}

output "network_id" {
  description = "격리 네트워크 ID"
  value       = cloudstack_network.main.id
}

output "lb_public_ip" {
  description = "LB 공용 IP (VPN 연결 상태에서만 접근 가능)"
  value       = cloudstack_ipaddress.lb.ip_address
}

output "lb_private_ips" {
  description = "LB 사설 IP 목록"
  value       = cloudstack_instance.lb[*].ip_address
}

output "lb_ssh_commands" {
  description = "LB SSH 접속 명령"
  value       = [for i in range(var.lb_count) : "ssh -p ${var.lb_ssh_public_port + i} ubuntu@${cloudstack_ipaddress.lb.ip_address}"]
}

output "service_url" {
  description = "서비스 주소 (VPN 연결 상태에서만 접근 가능)"
  value       = "http://${cloudstack_ipaddress.lb.ip_address}"
}

output "web_private_ips" {
  description = "web 서버 사설 IP 목록"
  value       = cloudstack_instance.web[*].ip_address
}

output "cache_private_ip" {
  description = "cache 서버 사설 IP"
  value       = cloudstack_instance.cache.ip_address
}

output "db_private_ip" {
  description = "db 서버 사설 IP"
  value       = cloudstack_instance.db.ip_address
}

output "data_ssh_commands" {
  description = "cache·db SSH 접속 명령 (lb-1을 거쳐 들어간다)"
  value       = [for ip in [local.cache_ip, local.db_ip] : "ssh -J ubuntu@${cloudstack_ipaddress.lb.ip_address}:${var.lb_ssh_public_port} ubuntu@${ip}"]
}

output "web_ssh_commands" {
  description = "web 서버 SSH 접속 명령 (lb-1을 거쳐 들어간다)"
  value       = [for ip in local.web_ips : "ssh -J ubuntu@${cloudstack_ipaddress.lb.ip_address}:${var.lb_ssh_public_port} ubuntu@${ip}"]
}

output "grafana_tunnel_command" {
  description = "Grafana 보기: 이 명령을 켜 둔 채 브라우저에서 http://localhost:3000 접속"
  value       = "ssh -N -L 3000:localhost:3000 -J ubuntu@${cloudstack_ipaddress.lb.ip_address}:${var.lb_ssh_public_port} ubuntu@${local.monitor_ip}"
}
