# 재생성 후 동작 확인 (2026-12-13)
- 전체 삭제 08:59:38 ~ 09:00:24, 다시 만들기 09:00:59 ~ 09:02:22
- web 3대가 모두 캐시·DB에 연결돼 정상 응답한 것을 확인한 시각: 09:04:13

```
      5 x-lb: lb-1 "server":"web-1" "redis":true,"db":true 
      5 x-lb: lb-1 "server":"web-2" "redis":true,"db":true 
      5 x-lb: lb-1 "server":"web-3" "redis":true,"db":true 
      5 x-lb: lb-2 "server":"web-1" "redis":true,"db":true 
      4 x-lb: lb-2 "server":"web-2" "redis":true,"db":true 
      6 x-lb: lb-2 "server":"web-3" "redis":true,"db":true 
```

궁합 조회 2번 (두 번째는 캐시에서 응답):
```
{"score":56,"relations":{"day_stem":"상극","day_branch":"육합","year_branch":"보통"},"elements":{"total":{"목":2,"화":1,"토":3,"금":2,"수":0},"missing":["수"]},"person_a":{"pillars":{"year":"무인","day":"신유"},"elements":{"목":1,"화":0,"토":1,"금":2,"수":0}},"person_b":{"pillars":{"year":"정축","day":"갑진"},"elements":{"목":1,"화":1,"토":2,"금":0,"수":0}},"cached":false,"server":"web-2"}
{"score":56,"relations":{"day_stem":"상극","day_branch":"육합","year_branch":"보통"},"elements":{"total":{"목":2,"화":1,"토":3,"금":2,"수":0},"missing":["수"]},"person_a":{"pillars":{"year":"무인","day":"신유"},"elements":{"목":1,"화":0,"토":1,"금":2,"수":0}},"person_b":{"pillars":{"year":"정축","day":"갑진"},"elements":{"목":1,"화":1,"토":2,"금":0,"수":0}},"cached":true,"server":"web-2"}
```

- 서버 상태:
  - lb-1: ufw active status: done 
  - lb-2: ufw active status: done 
  - web-1: ufw active status: done 
  - web-2: ufw active status: done 
  - web-3: ufw active status: done 
  - cache: ufw active status: done 
  - db: ufw active status: done 
  - monitor: ufw active status: running 
- terraform plan: No changes. Your infrastructure matches the configuration.

## 기록 복원 (삭제 전에 받아 둔 백업 사용)
| 시각 | 일 |
|---|---|
| 08:59:24 | 삭제 전 백업 완료, 기록 939,840건 (PC에 24MB) |
| 08:59:38 | 전체 삭제 시작 (db 서버도 삭제) |
| 09:02:22 | 전체 다시 만들기 완료 |
| 09:05:17 | 백업 파일로 복원 시작, 20초 걸림 |
| 복원 후 | 복원된 기록 939840건, 마지막 2026-12-12 23:58:33.571 UTC |
| 이어서 | 새 조회 1건을 보내 939841건으로 늘어난 것을 확인 (앱 계정의 저장 권한 정상) |

복원 시각은 다른 확인을 먼저 한 뒤라 늦다. 서비스 응답 자체는 09:04:13 이전에 돌아왔다. 전체 삭제 시작부터 정상 확인까지 4분 35초다.
