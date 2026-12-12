#!/usr/bin/env bash
# 클라우드 안(monitor)에서 LB로 직접 보내 서버의 한계를 잰다 (tests/limit_client.py).
# 실행(Git Bash): bash scripts/limittest.sh <결과 이름>    단계 바꾸기: RATES=500,1000 STAGE_SEC=40
set -euo pipefail
cd "$(dirname "$0")/.."
name=${1:?결과 이름이 필요합니다}; RATES=${RATES:-400,800,1000,1200,1500}; SEC=${STAGE_SEC:-40}
S="ssh -F $HOME/.ssh/compat_final_config"; out=evidence/$name.md
dbq() { $S db "sudo mariadb -N -e \"select variable_value from information_schema.global_status where variable_name='Com_commit'; select count(*) from compat.compat_history\"" | tr '\n' ' '; }
begin=$(date '+%F %T'); b=($(dbq))
r=$($S monitor "python3 - $RATES $SEC" < tests/limit_client.py); sleep 3; a=($(dbq))
cpu() { $S monitor "curl -s localhost:9090/api/v1/query --data-urlencode 'query=100 * (1 - avg by (host) (rate(node_cpu_seconds_total{job=\"node\",mode=\"idle\"}[30s])))' -d time=$1" |
  grep -oE '"host":"[^"]+"[^]]*\]' | sed -E 's/"host":"([^"]+)".*,"([0-9.]+)"\]/\1 \2/'; }
{
  echo "# 서버 한계 시험: $name"; echo
  echo "- 시각: $begin ~ $(date +%T) KST, 커밋 $(git rev-parse --short HEAD)"
  echo "- 방법: monitor에서 LB 2대로 직접, 단계마다 ${SEC}초, 연결 200개를 이어서 사용 (tests/limit_client.py)"
  echo "- DB: 저장된 기록 $((a[1] - b[1]))건, 저장 횟수(commit) $((a[0] - b[0]))번"; echo
  echo "$r" | sed -E 's/ [^|]*\|$//; 2s/---\|$//'; echo
  echo "## 단계별 서버 CPU 사용률 (%, 마지막 30초 평균)"; echo
  echo "| 목표 RPS | lb-1 | lb-2 | web-1 | web-2 | web-3 | cache | db | monitor(보내는 쪽) |"; echo "|---|---|---|---|---|---|---|---|---|"
  echo "$r" | tail -n +3 | while IFS='|' read -r _ rate _ _ _ _ _ t _; do
    m=$(cpu $((t + SEC)) < /dev/null); row="|$rate|"
    for h in lb-1 lb-2 web-1 web-2 web-3 cache db monitor; do row+=" $(echo "$m" | awk -v h=$h '$1==h{printf "%.0f",$2;f=1} END{if(!f)printf "-"}') |"; done; echo "$row"
  done
} > "$out"
cat "$out"
