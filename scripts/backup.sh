#!/usr/bin/env bash
# db의 조회 기록을 백업해 PC의 backups/ 폴더에 둔다. (db 서버가 통째로 사라져도 남도록 서버 밖에 보관)
# 실행(Git Bash): bash scripts/backup.sh     주기 실행: Windows 작업 스케줄러에 1시간마다 등록 (RPO 1시간)
set -euo pipefail
cd "$(dirname "$0")/.."; mkdir -p backups
f=backups/compat-$(date +%Y%m%d-%H%M%S).sql.gz
ssh -F ~/.ssh/compat_final_config db 'sudo mariadb-dump --single-transaction --quick compat | gzip' > "$f.part"
gzip -t "$f.part" && zcat "$f.part" | tail -1 | grep -q 'Dump completed' || { echo "백업 실패"; rm -f "$f.part"; exit 1; }
mv "$f.part" "$f"
echo "$(date '+%F %T') 백업 완료: $f ($(du -h "$f" | cut -f1))"
