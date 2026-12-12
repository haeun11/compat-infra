# 보안 점검 결과와 조치

검사 실행: `bash scripts/check.sh` (fmt, validate, trivy + `policy/code`, gitleaks), `bash scripts/check-plan.sh` (plan 결과를 `policy/plan` 규칙으로 검사)

## 조치한 것
| 찾은 문제 | 찾은 방법 | 조치 | 근거 |
|---|---|---|---|
| VM 비밀번호 기본값이 코드에 있었음 | 사람·AI 검토, 이후 규칙 USR-0002로 자동화 | 기본값 삭제, 새 무작위 값을 tfvars로만 받음 | evidence/18 (조치 전 커밋에서는 걸리고 현재는 통과) |
| 서버 7대 모두 SSH 비밀번호 로그인이 켜져 있음 | 서버 설정 확인 | 열쇠로만 로그인, root 로그인 금지 (W7 B1 기준), 공개키가 없으면 plan이 실패 | 적용 완료: 조치 전 evidence/17, 조치 후 evidence/20 (plan 19, apply 21) |
| lb·web 4대의 내부 방화벽이 꺼져 있음 | 서버 설정 확인 | ufw를 켜고 필요한 문만 허용 | 적용 완료: 조치 전 evidence/17, 조치 후 evidence/20 (plan 19, apply 21) |
| 허용 출처를 실수로 넓힐 수 있음 | 코드 검토 | `vpn_cidr` validation, 코드 규칙 USR-0001, plan 규칙 USR-0101 | evidence/18, 22 |

## 조치하지 않은 것과 이유
| 남은 위험 | 이유와 보완 |
|---|---|
| user_data와 tfstate에 비밀번호가 들어감 | 비밀값 저장소(Vault 등)를 따로 운영할 여유가 없다. 대신 tfstate·tfvars를 Git에서 제외하고, 서버 안 파일은 root만 읽게(0600) 했다 |
| 나가는 통신(Egress)의 목적지를 제한하지 않음 | apt·pip 서버 주소가 자주 바뀐다. 대신 포트를 53, 80, 443으로 제한했다 |
| HTTPS를 쓰지 않음 | VPN 안에서만 접속하는 서비스이고 도메인이 없다. 외부에 공개한다면 먼저 적용해야 한다 |

## 검사 도구의 한계
- trivy 기본 규칙 중 CloudStack용은 1개(CLDSTK-0001)뿐이고, `templatefile()`로 만든 user_data는 내용을 읽지 못한다. plan 결과에도 해시로만 나온다. 그래서 SSH·ufw 설정은 자동 규칙이 아니라 서버에서 직접 확인한다.
- trivy는 방화벽 `rule` 블록 안쪽을 직접 만든 규칙에 넘겨주지 않는다. 그래서 USR-0001은 허용 출처 변수를 검사한다. `rule`에 직접 적은 주소는 plan 결과 검사(USR-0101)가 잡는다.
