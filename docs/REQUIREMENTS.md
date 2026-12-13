# 과제 요구사항 체크리스트

원문: `_course/final-guide.txt` (최종 과제 안내서). 이 표는 원문을 작업용으로 요약한 것이며, 애매하면 원문이 기준이다.
상태: ⬜ 안 함 · 🟨 진행 중 · ✅ 완료 (근거 파일/캡처 위치를 같이 적는다)

> 채점 원칙: 항목마다 충족(전부) / 부분 충족(절반) / 미충족(0). **측정값·캡처·코드 같은 근거 없이 설명만 있으면 미충족.**

## 필수 (안 하면 큰 감점)
| 항목 | 상태 | 근거 |
|---|---|---|
| 인프라 자원(네트워크, VM, LB, 보안 규칙, 스토리지)을 Terraform으로 생성. 콘솔에서 만든 건 인정 안 됨 (미사용 시 ③ 12점 0점) | 🟨 | terraform/, evidence/01~03, 07~14 (네트워크·LB·web·cache·db·모니터링 완료) |
| destroy 후 apply로 재생성 가능 | ✅ | evidence/38~40 (21개 삭제, 21개 생성, 기록 복원까지) |
| `terraform fmt`·`validate` 통과, variables.tf / outputs.tf 분리, `terraform.tfvars.example`만 제공 | 🟨 | terraform/ |
| 정적 분석 1개 이상(tflint / trivy config / Checkov) + 결과 캡처 + 조치 내용(미조치는 사유) | 🟨 | docs/SECURITY.md, evidence/15, 17~22 (검사와 조치 완료, 리포트에 옮기면 끝) |
| 시나리오 2개 이상 재현·대응, **그중 하나는 S1 또는 S4** | ✅ | scenarios/S1-web-down.md, S2-growth.md |
| 시크릿(API 키, 비밀번호, tfvars, tfstate, .env, 키 파일) 실제 값이 제출물·캡처·커밋 이력에 없음 (위반 시 -10점) | 🟨 | .gitignore, evidence/16 (gitleaks 이력 검사 0건. 예전 기본 비밀번호는 2026-12-13 이력에서 \*\*\*\*로 바꿈) |
| 캡처에서 IP, 키, 계정 정보 가림 | ⬜ | |
| 오픈소스 사용 시 THIRD_PARTY.md (이름, 버전, 라이선스, 출처) (위반 시 -5점) | ✅ | THIRD_PARTY.md |
| 실제 개인정보 사용 금지, 서비스 이름이 실제 회사와 겹치지 않게 | ✅ | docs/SPEC.md |

## 권장 (2점)
| 항목 | 상태 | 근거 |
|---|---|---|
| Policy as Code 규칙 2개 이상 (OPA/Conftest, Checkov 커스텀) **또는** CI 파이프라인(push 시 fmt·validate·정적 분석) — 둘 중 하나만 동작해도 2점 | ✅ | policy/plan 규칙 3개(scripts/check-plan.sh), policy/code 규칙 3개(scripts/check.sh), evidence/18, 22 (위반 사본이 걸리는 것 확인) |
| 공개 GitHub 저장소 주소를 README에 (+2점, 공개 전 gitleaks 등 시크릿 스캔) | ✅ | README.md, evidence/41 (공개 전 gitleaks 이력 검사 0건) |

## 평가 항목 (100점)
### ① 기획·요구사항 (8)
- [ ] 문제와 사용자 (2)
- [ ] 우선순위와 수치 목표 (3)
- [ ] 규모 가정과 산정 근거 (3)

### ② 인프라 설계 (20)
- [x] 아키텍처·워크플로우 도식과 **구현의 일치** (4)
- [x] 이중화와 SPOF 제거 (5) — docs/ARCHITECTURE.md 5절, scenarios/S1-web-down.md, evidence/27
- [x] 부하 분산·확장·캐시 (5) — scenarios/S2-growth.md, evidence/35, 40
- [ ] 네트워크와 접근 경로 분리 (3)
- [x] 모니터링 (안내서: 1~7주차 내용이 설계에 드러나야 함) — terraform/monitor.tf, evidence/12~14
- [x] 대안 비교와 트레이드오프 (3) — docs/ARCHITECTURE.md 6절

### ③ 구축·재현성 (12)
- [x] 서비스 동작 (4) — evidence/40
- [x] Terraform 배포와 destroy 후 재생성 (5) — evidence/34, 38~40
- [x] fmt·validate 통과와 변수 분리 (3) — evidence/33

### ④ 검증·수치 (15)
- [x] 부하 테스트와 병목 분석 (5) — 피크 RPS, p95, 병목 지점, 개선 전후 — evidence/23~26, 35
- [x] 장애 주입과 페일오버 측정 (4) — scenarios/S1-web-down.md
- [x] SLI·SLO 정의와 달성 여부 (3) — docs/SLO.md
- [x] 백업·복구와 RPO·RTO 측정 (3) — evidence/28 (복사본 DB로 훈련)

### ⑤ 보안·DevSecOps (10)
- [x] 접근 제어·최소 권한·네트워크 분리 (3) — evidence/11, 20
- [x] Terraform 정적 분석과 조치 (3) — docs/SECURITY.md, evidence/15, 18, 20
- [x] Policy as Code 또는 파이프라인 (2) — policy/, evidence/18, 22
- [x] 시크릿 관리와 라이선스 정리 (2) — evidence/16, THIRD_PARTY.md

### ⑥ AI 활용 (8)
- [ ] 활용 범위와 방법, 사전 설계·지침 (2) — CLAUDE.md, docs/SPEC.md
- [ ] AI 결과를 확인한 방법 (3)
- [ ] **AI가 틀린 사례 분석 2건 이상** (3) — ai-log.md

### ⑦ 창의·상용화 (7)
- [x] 문제 선택과 차별점 (2) — docs/BUSINESS.md 1절
- [x] 비용 구조: 월 비용, 사용자당 비용 (3) — docs/BUSINESS.md
- [x] 규모가 커질 때 바뀌는 점과 위험 요소 (2) — docs/BUSINESS.md 5절

### ⑧ 시나리오 대응 (20) — 시나리오마다
- [x] 상황 설정과 대응 목표 (4)
- [x] 재현과 대응 증거: **분 단위 타임라인**, 로그, 캡처 (6)
- [x] 개선 설계(Terraform 변경 포함)와 **전후 수치 비교** (6)
- [x] 포스트모템: 근본 원인, 재발 방지 (4)

## 리포트 (docs/REPORT.md + REPORT.pdf, 내용 동일, 본문 10~30쪽)
> 2026-12-13: REPORT.md 초안 작성. 하은 검토 후 PDF를 만든다.
- [x] 서비스 소개, 우선순위, 요구사항과 규모 가정
- [x] 전체 아키텍처 구성도와 설계 근거(대안 비교, SPOF)
- [x] 워크플로우 도식: 요청 처리 흐름, 배포 흐름, 시나리오 대응 흐름
- [x] Terraform 구성과 재현 방법, 정적 분석·정책 검사 결과
- [x] 정량 수치 측정 결과(부하, 페일오버, SLO, 백업·복구)
- [x] 시나리오 대응 기록, AI 활용 기록
- [x] 비용과 상용화 검토, 회고

## 제출
- 마감: 12/14 12:00 정오 (LMS 게시물 기준) / 당일 23:59까지 지각 제출 시 총점 20% 감점, 이후 불가
- LMS에 `학번_이름_최종과제.zip` 1개: 리포트 PDF, docs/REPORT.md, 코드 전체, 캡처 (시연 영상 권장)
- zip에서 제외: `.terraform/`, `*.tfstate`, `tf.plan`, `*.tfplan`(plan 파일에는 시크릿이 들어 있음), 실제 tfvars, `.env`, 키 파일, `node_modules`, `_course/`
