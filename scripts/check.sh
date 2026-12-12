#!/usr/bin/env bash
# 코드 자동 검사: fmt → validate → trivy(기본 규칙 + policy/code의 직접 만든 규칙) → gitleaks
# 실행(Git Bash): bash scripts/check.sh        하나라도 걸리면 실패로 끝난다.
# 비밀값 파일(tfvars, tfstate, plan)을 읽지 않도록, Git이 관리하는 파일만 임시 폴더에 복사해 검사한다.
set -uo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git ls-files -z --cached --others --exclude-standard | while IFS= read -r -d '' f; do
  [ -f "$f" ] && mkdir -p "$tmp/$(dirname "$f")" && cp "$f" "$tmp/$f"
done
result=0
run() { # 이름, 명령...
  local name=$1; shift
  echo "== $name"
  if "$@"; then echo "-> 통과"; else echo "-> 실패"; result=1; fi
}
run "terraform fmt" terraform -chdir="$tmp/terraform" fmt -check -recursive
run "terraform validate" terraform -chdir=terraform validate -no-color
run "trivy config (기본 규칙 + policy/code)" trivy config --quiet --exit-code 1 \
  --config-check "$tmp/policy/code" --check-namespaces user --raw-config-scanners terraform \
  --tf-vars "$tmp/terraform/terraform.tfvars.example" "$tmp/terraform"
run "gitleaks (커밋 이력)" gitleaks git --redact --no-banner --no-color .
exit $result
