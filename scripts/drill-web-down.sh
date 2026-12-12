#!/usr/bin/env bash
# S1 장애 실험: web-1을 강제로 끈 뒤(전원 차단과 같은 강제 재시작) 약 1분 30초 뒤에 다시 켜지게 하고,
# 그동안 사용자가 겪는 일을 0.25초마다 기록한다. 본인 과제 서버에서만 실행한다.
# 실행(Git Bash): bash scripts/drill-web-down.sh <결과 이름>    예: bash scripts/drill-web-down.sh s1-before
set -uo pipefail
cd "$(dirname "$0")/.."
name=${1:?결과 이름이 필요합니다}
URL=$(terraform -chdir=terraform output -raw service_url)
S="ssh -F $HOME/.ssh/compat_final_config"
log=scenarios/$name-curl.log; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
body='{"person_a":{"birth_date":"1998-03-15"},"person_b":{"birth_date":"1997-07-01"}}'
TOTAL=${TOTAL:-170}

# 다시 켜질 때 네트워크를 60초 늦게 켜는 임시 설정 (사람이 알아차리고 켜는 시간을 흉내 낸다). 실험 뒤 지운다.
$S web-1 'printf "[Unit]\nDefaultDependencies=no\nAfter=local-fs.target\nBefore=network-pre.target\nWants=network-pre.target\n[Service]\nType=oneshot\nExecStart=/bin/sleep 60\n[Install]\nWantedBy=sysinit.target\n" | sudo tee /etc/systemd/system/drill-delay.service >/dev/null; sudo systemctl daemon-reload; sudo systemctl enable drill-delay.service 2>/dev/null; sync'

one() { # 요청 1개: 보낸 시각, 걸린 시간, 응답 코드, LB, 서버
  local t r; t=$(date +%H:%M:%S.%3N)
  r=$(curl -s -m 10 -D "$tmp/h$1" -w '\n%{http_code} %{time_total}' -H 'Content-Type: application/json' -d "$body" "$URL/api/compat")
  echo "$t 코드=$(echo "$r" | tail -1 | cut -d' ' -f1) 시간=$(echo "$r" | tail -1 | cut -d' ' -f2)초 $(tr -d '\r' < "$tmp/h$1" | grep -i '^x-lb' | cut -d' ' -f2) $(echo "$r" | grep -oE '"server":"[^"]+"' | cut -d'"' -f4)" >> "$tmp/log"
  rm -f "$tmp/h$1"
}
begin=$(date +%s); i=0; injected=""
while [ $(($(date +%s) - begin)) -lt "$TOTAL" ]; do
  if [ -z "$injected" ] && [ $(($(date +%s) - begin)) -ge 15 ]; then
    injected=$(date +%H:%M:%S.%3N); inj_epoch=$(date +%s)
    (timeout 10 $S web-1 'echo 1 | sudo tee /proc/sys/kernel/sysrq >/dev/null; echo b | sudo tee /proc/sysrq-trigger' >/dev/null 2>&1 &)
  fi
  one $i & i=$((i + 1)); sleep 0.2
done
wait
sort "$tmp/log" > "$log"
$S web-1 'sudo systemctl disable drill-delay.service 2>/dev/null; sudo rm -f /etc/systemd/system/drill-delay.service; sudo systemctl daemon-reload'
end=$(date +%s)
q() { $S monitor "curl -s 'localhost:9090/api/v1/query_range' --data-urlencode 'query=$1' -d start=$inj_epoch -d end=$end -d step=1" | grep -oE '\[[0-9.]+,"[01]"\]' | tr -d '[]"' ; }
kst() { date -d "@${1%.*}" +%H:%M:%S; }
p=$(q 'probe_success{job="http_ok",host="web-1"}'); a=$(q 'ALERTS{alertname="ServiceProbeFailed",host="web-1",job="http_ok",alertstate="firing"}')
{
  echo "# 장애 실험: $name ($(date +%F), 시각은 KST)"; echo
  echo "| 구분 | 시각 | 내용 |"; echo "|---|---|---|"
  echo "| 주입 | $injected | web-1 강제 종료 |"
  echo "| 모니터링 감지 | $(x=$(echo "$p" | awk -F, '$2==0{print $1;exit}'); [ -n "$x" ] && kst "$x" || echo 없음) | Prometheus의 web-1 점검이 처음 실패 |"
  echo "| 알림 | $(x=$(echo "$a" | head -1 | cut -d, -f1); [ -n "$x" ] && kst "$x" || echo 없음) | ServiceProbeFailed 알림 (15초 넘게 실패) |"
  awk -v inj="$injected" '
    function s(t, x){split(t,x,":"); return x[1]*3600+x[2]*60+x[3]}
    {t=$1; split($2,c,"="); split($3,d,"="); sub("초","",d[2]); d[2]+=0; n++; if (s(t)>=s(inj)) {
      m++; if(c[2]!=200){f++; bad=1} else bad=0; if(d[2]>1){sl++; if(d[2]>mx)mx=d[2]; bad=1}
      if(bad){e=s(t)+d[2]; if(e>last){last=e; lt=t}}
      if($5=="web-1" && s(t)>s(inj)+20 && !r){r=t} } }
    END{printf "| 사용자 영향 끝 | %s | 마지막으로 실패하거나 1초 넘게 걸린 요청이 끝난 시각 (주입 후 %.1f초) |\n", (last? sprintf("%02d:%02d:%06.3f",int(last/3600),int(last%3600/60),last%60):"영향 없음"), (last?last-s(inj):0);
        printf "| 복구 | %s | web-1이 다시 응답 (주입 후 %.0f초) |\n\n", (r?r:"아직"), (r?s(r)-s(inj):0);
        printf "주입 후 요청 %d개 중 실패 %d개, 1초 넘게 걸린 요청 %d개, 가장 오래 걸린 요청 %.1f초\n", m, f, sl, mx}' "$log"
  echo; echo "원본 로그: $log (0.25초 간격 curl)"
} | tee "scenarios/$name.md"
