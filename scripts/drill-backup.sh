#!/usr/bin/env bash
# 백업·복구 훈련. 실제 DB는 건드리지 않고 복사본(compat_drill)에서 사고를 낸 뒤 되돌린다.
# 순서: 복사본 만들기 → 백업 → 새 기록 100건 → 사고(표 삭제) → 복원 → 확인
# 실행(Git Bash): bash scripts/drill-backup.sh <결과 이름>
set -euo pipefail
cd "$(dirname "$0")/.."; name=${1:?결과 이름이 필요합니다}
S="ssh -F $HOME/.ssh/compat_final_config"; D=compat_drill; t() { date +%H:%M:%S; }
sql() { $S db "sudo mariadb -N $2 -e \"$1\"" < /dev/null; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"; sql "drop database if exists compat_drill" "" || true' EXIT
$S db "sudo mariadb -e 'drop database if exists $D; create database $D'; sudo mariadb-dump --single-transaction --quick compat | sudo mariadb $D" < /dev/null
n0=$(sql "select count(*) from compat_history" $D)
a=$(t); as=$(date +%s); $S db "sudo mariadb-dump --single-transaction --quick $D | gzip" < /dev/null > "$tmp/b.gz"; gzip -t "$tmp/b.gz"; b=$(t); be=$(date +%s)
sql "insert into compat_history (created_at,pair_key,score,cache_hit,server) select utc_timestamp(3), md5(seq), 50, 0, 'drill' from seq_1_to_100" $D
n1=$(sql "select count(*) from compat_history" $D); c=$(t)
sql "drop table compat_history" $D; d=$(t); ds=$(date +%s)
e=$(sql "select count(*) from compat_history" $D 2>&1 || true); e=$(grep -o 'ERROR 1146' <<< "$e" || echo '확인 실패')
$S db "gunzip | sudo mariadb $D" < "$tmp/b.gz"
n2=$(sql "select count(*) from compat_history" $D); f=$(t); fs=$(date +%s)
{
  echo "# 백업·복구 훈련: $name ($(date +%F), 시각은 KST)"; echo
  echo "실제 조회 기록은 그대로 두고, 같은 내용의 복사본 DB에서 진행했다."; echo
  echo "| 시각 | 한 일 | 기록 수 |"; echo "|---|---|---|"
  echo "| $a ~ $b | 백업 (mariadb-dump, PC로 내려받기) | $n0 |"; echo "| $c | 백업 뒤 새 기록 100건 추가 | $n1 |"
  echo "| $d | 사고: 기록 표 삭제 ($e로 없어진 것 확인) | 0 |"; echo "| $f | 백업 파일로 복원 완료 | $n2 |"; echo
  echo "| 지표 | 목표 | 이번 훈련 |"; echo "|---|---|---|"
  echo "| RTO (복구까지 걸린 시간) | 15분 | $((fs - ds))초 |"
  echo "| RPO (잃은 기록의 시간) | 1시간 | 백업 시작부터 사고까지 $((ds - as))초, 잃은 기록 $((n1 - n2))건 |"; echo
  echo "- 백업 파일 크기: $(du -h "$tmp/b.gz" | cut -f1), 백업에 걸린 시간 $((be - as))초"
} | tee "evidence/$name.md"
