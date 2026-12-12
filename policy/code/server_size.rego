# METADATA
# title: 서버 디스크는 20GB를 넘지 않는다
# description: 계정 스토리지 한도(240GB)를 지키기 위해 모든 서버가 root_disk_size를 20 이하로 적어야 한다
# custom:
#   id: USR-0003
#   severity: MEDIUM
#   input:
#     selector:
#       - type: terraform-raw
package user.compat.server_size

import rego.v1

limit_gb := 20

within_limit(server) if server.attributes.root_disk_size.value <= limit_gb

deny contains res if {
	some server in input.modules[_].blocks
	server.kind == "resource"
	server.type == "cloudstack_instance"
	not within_limit(server)
	res := result.new(sprintf("%s: 디스크 크기가 없거나 %dGB를 넘는다", [server.name, limit_gb]), server)
}
