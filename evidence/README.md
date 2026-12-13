# 7~8단계 측정 목록 (2026-12-13)
| 파일 | 내용 |
|---|---|
| 23-load-before.md | 개선 전 단계 부하 (PC, k6) |
| 24-limit-before.md | 개선 전 서버 한계 (클라우드 안) |
| 25-limit-after.md | 개선 후 서버 한계 |
| 26-load-after.md | 개선 후 단계 부하 (같은 조건) |
| 27-lb-down.md | LB 1대의 Nginx 정지 실험과 curl 로그 |
| 28-backup-drill.md | 백업·복구 훈련 |
| 29~30-grafana-load-*.png | 부하 시험 중 CPU 그래프 (개선 전, 후) |
| 31~32-grafana-s1-*.png | S1 장애 실험 중 화면 (개선 전, 후) |
| 33-check-pass.png | scripts/check.sh 통과 화면 (계정 이름은 잘라 냄) |
| 34-apply-web3.txt | web-3 추가 apply (52초) |
| 35-limit-web3.md | web 3대에서 서버 한계 |
| 36-grafana-web3.png, 37-grafana-s1-final.png | web 3대 부하, 장애 재실험 화면 |
| 38-destroy.txt, 39-recreate.txt | 전체 삭제, 전체 다시 만들기 |
| 40-recreate-check.md | 재생성 후 동작 확인과 기록 복원 |
| 41-actions-pass.jpg | push 때 자동 검사 통과 화면 (fmt, validate, tflint, trivy, 앱 테스트) |
| 42-pc-port-limit.md | PC에서 보내는 시험이 800 RPS쯤에서 막히는 원인 |
| 43-hourly-backup.md | 1시간마다 자동 백업이 돈 기록 |
