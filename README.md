# 사주 궁합 계산 서비스 인프라

로테이션 소개팅 업체와 혼술바가 태블릿에서 부르는 **궁합 계산 API**의 인프라다. 인프라 설계 및 구축 최종 과제이며, 모든 자원을 Terraform으로 만든다.

저장소: https://github.com/haeun11/compat-infra

- 우선순위: 1순위 성능·확장, 2순위 가용성
- 구성: LB 2대(Nginx), web 3대(FastAPI), cache(Redis), db(MariaDB), monitor(Prometheus·Grafana)

## 구성도
```mermaid
flowchart LR
  c["업장 기기"] --> v["가상 라우터<br/>공용 IP"]
  v --> l1["lb-1"] & l2["lb-2"]
  l1 & l2 --> w1["web-1"] & w2["web-2"] & w3["web-3"]
  w1 & w2 & w3 --> r[("cache")] & d[("db")]
  m["monitor"] -.-> l1 & l2 & w1 & w2 & w3 & r & d
```
자세한 구성도와 요청·배포·시나리오 흐름도: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)

## 주요 수치 (2026-12-13 측정)
| 항목 | 목표 | 결과 |
|---|---|---|
| 100 RPS에서 p95 | 300ms 이하 | 28ms |
| 100 RPS에서 에러율 | 1% 미만 | 0% |
| 처리 한계 (클라우드 안에서 측정) | 100 RPS 이상 | 1,500 RPS까지 에러 0%, p95 8ms (web 3대) |
| web 1대 정지 때 실패한 요청 | 실패 10초 이내 | 33개 → 개선 후 0개 |
| DB 복원 시간 | 15분 | 11초 |
| 전체 삭제 후 다시 만들기 | - | 삭제 46초, 생성 83초 |
| 월 비용 (AWS 정가로 환산) | - | 약 170달러, 이용자 1명당 약 29원 |

전체 표와 측정 조건: [docs/SLO.md](docs/SLO.md)

## 실행 방법 (Windows Git Bash, VPN 연결 필요)
필요한 것: Terraform 1.17, Solid Cloud API 키, SSH 키

1. `cp terraform/terraform.tfvars.example terraform/terraform.tfvars` 후 자기 값을 넣는다. 비밀번호는 `bash scripts/add-passwords.sh`가 만든다.
2. 검사: `bash scripts/check.sh`
3. 배포: `terraform -chdir=terraform init`, `plan`, `apply`
4. 확인: `curl "$(terraform -chdir=terraform output -raw service_url)/health"`
5. 정리: `terraform -chdir=terraform destroy`

| 하고 싶은 일 | 명령 |
|---|---|
| 부하 테스트 | `bash scripts/loadtest.sh 이름` |
| 서버 한계 시험 | `bash scripts/limittest.sh 이름` |
| 장애 실험 | `bash scripts/drill-web-down.sh 이름` |
| DB 백업, 복원 | `bash scripts/backup.sh`, `bash scripts/restore.sh 파일` |
| 백업 훈련 (복사본 사용) | `bash scripts/drill-backup.sh 이름` |

## 폴더
| 위치 | 내용 |
|---|---|
| terraform/ | 인프라 코드와 서버 설정 템플릿 |
| policy/ | 직접 만든 정책 검사 규칙 |
| app/, tests/ | API 프로그램, 부하 테스트 |
| scenarios/ | [S1 장애](scenarios/S1-web-down.md), [S2 성장](scenarios/S2-growth.md) |
| evidence/ | 측정 결과와 캡처 |
| docs/ | [스펙](docs/SPEC.md), [보안](docs/SECURITY.md), [비용](docs/BUSINESS.md), [SLO](docs/SLO.md) |
| ai-log.md | AI 활용 기록 |
| .github/workflows/ | push할 때 코드 자동 검사 |
