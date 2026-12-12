# METADATA
# title: 인바운드 허용 출처를 넓게 열지 않는다
# description: 방화벽 허용 출처인 vpn_cidr의 기본값은 /24보다 넓으면 안 된다 (0.0.0.0/0 포함). tfvars로 넣는 값은 variables.tf의 validation이 plan 때 검사한다
# custom:
#   id: USR-0001
#   severity: CRITICAL
#   input:
#     selector:
#       - type: terraform-raw
package user.compat.firewall_source

import rego.v1

# trivy는 resource 안쪽의 rule 블록을 규칙에 넘겨주지 않는다. 그래서 허용 출처를 정하는 변수를 검사한다.
narrow(cidr) if to_number(split(cidr, "/")[1]) >= 24

deny contains res if {
	some block in input.modules[_].blocks
	block.kind == "variable"
	block.name == "vpn_cidr"
	cidr := block.attributes["default"].value
	not narrow(cidr)
	res := result.new(sprintf("vpn_cidr 기본값이 너무 넓다: %s", [cidr]), block)
}
