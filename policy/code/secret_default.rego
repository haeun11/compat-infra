# METADATA
# title: 비밀값 변수에 기본값을 두지 않는다
# description: sensitive 변수와 이름에 password, secret, api_key가 든 변수는 default가 있으면 안 된다
# custom:
#   id: USR-0002
#   severity: HIGH
#   input:
#     selector:
#       - type: terraform-raw
package user.compat.secret_default

import rego.v1

is_secret(block) if block.attributes.sensitive.value == true

is_secret(block) if regex.match(`password|secret|api_key`, block.name)

deny contains res if {
	some block in input.modules[_].blocks
	block.kind == "variable"
	is_secret(block)
	block.attributes["default"]
	res := result.new(sprintf("변수 %s에 기본값이 있다", [block.name]), block)
}
