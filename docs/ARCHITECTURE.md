# 구성도, 흐름도, 대안 비교

실제 코드(terraform/)와 맞춘 그림이다. 구성이 바뀌면 이 문서도 고친다.

## 1. 전체 구성도
```mermaid
flowchart TB
  client["업장 태블릿·키오스크<br/>(VPN 접속)"]
  admin["관리자 PC<br/>(VPN + SSH 키)"]
  subgraph cloud["Solid Cloud · 격리 네트워크 192.168.0.0/24 (Terraform으로 생성)"]
    vr["가상 라우터 · 공용 IP<br/>방화벽: VPN 접속 주소만 80, 2220, 2221 허용<br/>로드밸런서 규칙 80번"]
    lb1["lb-1 (.20)<br/>Nginx"]
    lb2["lb-2 (.21)<br/>Nginx"]
    web1["web-1 (.10)<br/>FastAPI"]
    web2["web-2 (.11)<br/>FastAPI"]
    web3["web-3 (.12)<br/>FastAPI, S2에서 추가"]
    cache[("cache (.30)<br/>Redis")]
    db[("db (.40)<br/>MariaDB")]
    mon["monitor (.50)<br/>Prometheus · Grafana"]
  end
  client -->|80| vr
  admin -->|2220, 2221| vr
  vr -->|80 라운드로빈| lb1 & lb2
  lb1 & lb2 -->|8000 라운드로빈| web1 & web2 & web3
  web1 & web2 & web3 -->|6379| cache
  web1 & web2 & web3 -->|3306| db
  mon -.->|9100, /health 5초마다| lb1 & lb2 & web1 & web2 & web3 & cache & db
```

## 2. 요청 처리 흐름
```mermaid
sequenceDiagram
  participant C as 업장 기기
  participant V as 가상 라우터
  participant L as lb-1 또는 lb-2
  participant W as web-1, 2, 3 중 하나
  participant R as cache (Redis)
  participant D as db (MariaDB)
  C->>V: POST /api/compat (두 사람의 생년월일시)
  V->>L: LB 2대에 번갈아 전달
  L->>W: web에 번갈아 전달
  W->>R: 같은 조합의 결과가 있나?
  alt 있음 (캐시 적중)
    R-->>W: 저장된 결과
  else 없음
    W->>W: 궁합 계산
    W->>R: 결과 저장 (1시간)
  end
  W-->>C: 점수와 오행 요약
  W-)D: 조회 기록을 모아서 저장 (응답은 기다리지 않음)
```
cache나 db가 멈춰도 응답은 계속된다. cache가 없으면 매번 계산하고, 기록은 db가 돌아오면 넣는다.

## 3. 배포 흐름
```mermaid
flowchart LR
  a["코드 수정<br/>(AI 초안)"] --> b["scripts/check.sh<br/>fmt · validate · trivy · gitleaks"]
  b --> c["terraform plan"]
  c --> d["scripts/check-plan.sh<br/>plan 결과 정책 검사"]
  d --> e{"사람이 plan을<br/>읽고 승인"}
  e -->|승인| f["terraform apply"]
  e -->|거절| a
  f --> g["동작 확인 · evidence 저장"]
  g --> h["커밋 · push"]
  h --> i["GitHub Actions<br/>fmt · validate · tflint · trivy · 앱 테스트"]
```

## 4. 시나리오 대응 흐름
```mermaid
flowchart LR
  a["Prometheus<br/>5초마다 점검"] --> b["알림<br/>서비스 점검 실패 15초<br/>서버 다운 1분"]
  b --> c{"무엇이 문제인가<br/>Grafana · LB 로그"}
  c -->|"web 1대 응답 없음 (S1)"| d["LB가 자동으로 제외<br/>남은 web이 처리"]
  c -->|"web CPU 포화 (S2)"| e["web_count 2 → 3<br/>plan · 승인 · apply"]
  d --> f["서버 복구 → LB가 다시 포함"]
  e --> g["같은 부하로 재측정"]
  f --> h["포스트모템 · 설정 개선"]
  g --> h
```

## 5. 단일 장애 지점(SPOF)
| 부분 | 대수 | 멈추면 | 판단 |
|---|---|---|---|
| lb | 2 | 다른 LB가 모두 받음 (Nginx 정지 실험에서 실패 0개, evidence/27) | 이중화함 |
| web | 3 | 남은 2대가 처리 (S1에서 실패 0개) | 이중화함 |
| cache | 1 | 느려지지만 응답은 계속 (매번 계산) | 1대 유지. 다시 계산할 수 있는 값이다 |
| db | 1 | 응답은 계속, 기록은 web 메모리에 최대 1만 건 대기 | 1대 유지 + 백업. web까지 재시작되면 대기 중인 기록은 사라진다 |
| 가상 라우터 | 1 | 전체 중단 | 클라우드가 관리한다. 없애려면 다른 지역에 한 벌 더 필요하다 |
| monitor | 1 | 관측만 중단 | 1대 유지 |

## 6. 대안 비교와 트레이드오프
| 결정 | 고른 것 | 다른 방법 | 고른 이유 | 양보한 것 |
|---|---|---|---|---|
| LB 이중화 | 가상 라우터 LB 규칙 + Nginx 2대 | Keepalived VIP (W3) | 포트포워딩은 VM 1대에 묶여 VIP가 옮겨 가도 따라가지 않는다. 두 대가 동시에 일한다 | 멈춘 LB를 빼는 동작을 직접 조절할 수 없다 |
| 네트워크 | 격리 네트워크 1개 + 서버별 ufw | VPC 2계층 + ACL | 구조가 단순하고 수업 방식과 같다. ufw로 서버끼리도 필요한 문만 연다 | 계층 사이를 네트워크 장비에서 막지 못하고 서버마다 설정해야 한다 |
| 확장 | web을 옆으로 늘리기 (2 → 3) | 큰 서버로 바꾸기 | 장애에도 강해지고 멈추지 않고 늘릴 수 있다 | 서버 수만큼 관리할 것이 늘어난다 |
| 기록 저장 | 응답 뒤에 모아서 저장 | 응답 전에 바로 저장 | 응답이 db 속도에 묶이지 않는다 | web이 갑자기 꺼지면 아직 못 넣은 기록을 잃는다 |
| 실행 환경 | VM + systemd | 쿠버네티스 | 서버 8대 규모에서는 관리할 것이 적다 | 자동 확장과 자동 복구를 직접 만들어야 한다 |
| db | Small 1대 + 백업 | 주·복제 2대 | 기록이 없어도 응답에는 문제가 없고 비용이 절반이다 | db가 고장 나면 마지막 백업 뒤의 기록을 잃는다 |
