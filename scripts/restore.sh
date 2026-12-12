#!/usr/bin/env bash
# 백업 파일로 db의 조회 기록 표를 되돌린다. 지금 표의 내용은 백업 시점 내용으로 바뀐다.
# 실행(Git Bash): bash scripts/restore.sh backups/compat-....sql.gz
set -euo pipefail
cd "$(dirname "$0")/.."; f=${1:?백업 파일이 필요합니다}
gzip -t "$f"
ssh -F ~/.ssh/compat_final_config db 'gunzip | sudo mariadb compat' < "$f"
ssh -F ~/.ssh/compat_final_config db 'sudo mariadb -N -e "select concat(\"복원된 기록 \", count(*), \"건, 마지막 \", max(created_at), \" UTC\") from compat.compat_history"'
