#!/usr/bin/env bash
# terraform.tfvars에 비밀번호 3개를 무작위로 만들어 넣는다. 값은 화면에 나오지 않는다.
# 이미 있는 항목은 건드리지 않으므로 여러 번 실행해도 된다.
# 실행(Git Bash): bash scripts/add-passwords.sh
set -euo pipefail
cd "$(dirname "$0")/.."
f=terraform/terraform.tfvars
[ -f "$f" ] || { echo "$f 파일이 없습니다. terraform.tfvars.example을 복사해 먼저 만드세요."; exit 1; }

for name in vm_password redis_password db_password; do
  if grep -qE "^[[:space:]]*$name[[:space:]]*=" "$f"; then
    echo "$name: 이미 있음 (그대로 둠)"
  else
    printf '\n%s = "%s"\n' "$name" "$(openssl rand -hex 12)" >> "$f"
    echo "$name: 새로 넣음"
  fi
done
