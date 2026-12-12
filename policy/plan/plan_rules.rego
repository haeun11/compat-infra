# METADATA
# title: plan 결과 검사
# description: 실제로 만들어질 자원(terraform plan 결과)이 보안·한도 규칙을 지키는지 본다
# custom:
#   id: USR-0101
#   severity: CRITICAL
#   input:
#     selector:
#       - type: json
package user.compat.plan

import rego.v1

# scripts/check-plan.sh가 plan 결과를 {"plan": ...}로 감싸 넘긴다.
# 지워질 자원(after가 null)은 보지 않는다.
# 서버의 SSH·ufw 설정(user_data)은 plan에 해시로만 나와 여기서 볼 수 없다. 서버에서 직접 확인한다 (evidence/20).
resources contains r if {
	some r in input.plan.resource_changes
	r.mode == "managed"
	r.change.after != null
}

servers contains r if {
	some r in resources
	r.type == "cloudstack_instance"
}

# 규칙 1: 인바운드 방화벽은 /24보다 넓은 출처에 열지 않는다
deny contains res if {
	some r in resources
	r.type == "cloudstack_firewall"
	some rule in r.change.after.rule
	some cidr in rule.cidr_list
	to_number(split(cidr, "/")[1]) < 24
	res := result.new(sprintf("[출처] %s: 너무 넓은 주소 %s에 열려 있다", [r.address, cidr]), {})
}

# 규칙 2: 밖에 여는 문은 서비스(80)와 관리용 SSH(2220, 2221)뿐이다
allowed_ports := {"80", "2220", "2221"}

deny contains res if {
	some r in resources
	r.type == "cloudstack_firewall"
	some rule in r.change.after.rule
	some port in rule.ports
	not port in allowed_ports
	res := result.new(sprintf("[포트] %s: 허용 목록에 없는 문 %s", [r.address, port]), {})
}

# 규칙 3: 디스크는 서버당 20GB 이하 (계정 한도 240GB)
small_disk(s) if s.change.after.root_disk_size <= 20

deny contains res if {
	some s in servers
	not small_disk(s)
	res := result.new(sprintf("[디스크] %s: 20GB를 넘거나 크기가 없다", [s.address]), {})
}
