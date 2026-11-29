output "zone_id" {
  value = data.cloudstack_zone.dku.id
}

output "template_id" {
  value = data.cloudstack_template.ubuntu.id
}

output "web_ip" {
  description = "테스트 웹 서버 사설 IP"
  value       = cloudstack_instance.web.ip_address
}
