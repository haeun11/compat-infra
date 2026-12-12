#!/usr/bin/env bash
# plan 결과가 policy/plan 규칙을 지키는지 검사한다 (Policy as Code). VPN 연결이 필요하다.
# 실행(Git Bash): bash scripts/check-plan.sh [terraform plan에 줄 옵션...]
# plan에는 비밀값이 들어 있으므로 임시 폴더에만 두고, 끝나면 지운다. 화면에는 위반 내용만 나온다.
set -euo pipefail
cd "$(dirname "$0")/.."
win() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
terraform -chdir=terraform plan -lock=false -input=false -no-color -out="$(win "$tmp/p.tfplan")" "$@" | grep -E '^Plan:|^No changes' || true
[ -f "$tmp/p.tfplan" ] || { echo "plan 실패"; exit 2; }
mkdir "$tmp/in"
{ printf '{"plan":'; terraform -chdir=terraform show -json "$(win "$tmp/p.tfplan")"; printf '}'; } > "$tmp/in/wrapped.json"
n=$(grep -o '"type":"cloudstack_instance"' "$tmp/in/wrapped.json" | wc -l)
[ "$n" -gt 0 ] || { echo "검사할 서버가 없다: plan 형식을 확인할 것"; exit 2; }
if trivy config --quiet --exit-code 1 --misconfig-scanners json --config-check "$(win "$PWD/policy/plan")" \
  --check-namespaces user "$(win "$tmp/in")" > "$tmp/out.txt" 2>&1; then
  if grep -q ERROR "$tmp/out.txt"; then echo "규칙 오류"; exit 2; fi
  echo "plan 정책 검사: 통과"
else
  grep -E '^USR-|ERROR' "$tmp/out.txt" | cut -c1-200 || echo "검사 실행 실패"; echo "plan 정책 검사: 실패"; exit 1
fi
