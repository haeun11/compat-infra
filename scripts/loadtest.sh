#!/usr/bin/env bash
# k6 단계 부하 테스트를 돌리고, 같은 시간의 서버별 CPU 최댓값을 Prometheus에서 가져와 함께 저장한다.
# 실행(Git Bash): bash scripts/loadtest.sh <결과 이름>     예: bash scripts/loadtest.sh 23-load-before
# 단계 바꾸기: RATES=100,200 STAGE_SEC=30 bash scripts/loadtest.sh test
set -euo pipefail
cd "$(dirname "$0")/.."
name=${1:?결과 이름이 필요합니다}
export RATES=${RATES:-50,100,200,400,600} STAGE_SEC=${STAGE_SEC:-60}
export PATH="$PATH:/c/Program Files/k6"
BASE_URL=$(terraform -chdir=terraform output -raw service_url); export BASE_URL
out=evidence/$name.md; tmp=$(mktemp); trap 'rm -f "$tmp"' EXIT
prom() { ssh -F ~/.ssh/compat_final_config monitor "curl -s localhost:9090/api/v1/query --data-urlencode 'query=$1' --data-urlencode 'time=$2'" |
  grep -oE '"host":"[^"]+"[^]]*\]' | sed -E 's/"host":"([^"]+)".*,"([0-9.]+)"\]/\1 \2/' | sort; }
start=$(date +%s)
echo "시작 $(date '+%F %T')"
OUT=$(cygpath -m "$tmp" 2>/dev/null || echo "$tmp") k6 run --quiet --no-color tests/load.js 2>&1 | grep -vE "$(echo "$BASE_URL" | sed 's#http://##')" | tail -15 || true
{
  echo "# 부하 테스트: $name"; echo
  echo "- 시각: $(date -d "@$start" '+%F %T') ~ $(date '+%T') KST, 커밋 $(git rev-parse --short HEAD)"
  echo "- 방법: k6 단계 부하, 단계마다 ${STAGE_SEC}초, 요청은 POST /api/compat (tests/load.js)"; echo
  cat "$tmp"; echo
  echo "## 단계별 서버 CPU 사용률 (%, 단계 안 30초 평균)"; echo
  echo "| 목표 RPS | lb-1 | lb-2 | web-1 | web-2 | web-3 | cache | db |"; echo "|---|---|---|---|---|---|---|---|"
  i=0
  for r in ${RATES//,/ }; do
    t=$((start + i * (STAGE_SEC + 5) + STAGE_SEC))
    m=$(prom '100 * (1 - avg by (host) (rate(node_cpu_seconds_total{job="node",mode="idle"}[30s])))' "$t")
    row="| $r |"; for h in lb-1 lb-2 web-1 web-2 web-3 cache db; do row+=" $(echo "$m" | awk -v h=$h '$1==h{printf "%.0f",$2;f=1} END{if(!f)printf "-"}') |"; done
    echo "$row"; i=$((i + 1))
  done
} > "$out"
cat "$out"
