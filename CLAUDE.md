# AI 작업 규칙

이 저장소에서 AI(Claude)가 따르는 규칙이다. 사전에 정해 두고 그 안에서만 작업한다.

## 기준
- 설계 기준은 `docs/SPEC.md`다. 스펙에 없는 구성은 먼저 사람에게 묻고 스펙을 고친 뒤 만든다.
- 자원 합계는 계정 한도(8 vCPU · 16GB · VM 8대)를 넘지 않는다.
- Terraform provider는 `cloudstack/cloudstack ~> 0.5.0`으로 고정한다 (수업 W9 기준).

## 참고 자료 (작업 전에 확인)
- 과제 요구사항 원문: `_course/final-guide.txt` (안내서), `_course/final-notice.txt` (공지)
- 요구사항 체크리스트: `docs/REQUIREMENTS.md` — 단계를 끝낼 때마다 해당 항목 상태와 근거를 갱신한다
- 수업 실습 자료: `_course/W1~W9-*.txt` (PDF 원본도 같은 이름으로 있음)
  - 격리 네트워크·Egress·포트포워딩·방화벽: W1 / 이중화: W3 / LB: W4 / 캐시: W5 / 모니터링: W6 / 보안: W7 / Terraform: W9
- 수업 관례를 따른다 (예: 격리 네트워크 192.168.0.0/24, 게이트웨이 .1, 고정 사설 IP). 실습 자료와 다르게 하려면 이유를 먼저 설명한다.
- `_course/`는 참고용이며 Git과 제출물에 넣지 않는다.

## 역할 분담
- AI: 코드·설정 파일 작성, 오류 해석, 문서 초안
- 사람: `terraform plan` 결과를 직접 읽고 `apply`·`destroy`를 승인한다. AI는 plan 결과를 요약해 보여 준 뒤 승인을 받기 전에는 apply·destroy를 실행하지 않는다. 자동 승인(-auto-approve, 권한 자동 허용)은 쓰지 않는다.
- 사람: Git 커밋, 우선순위·시나리오 같은 판단

## 설명 방식
- 사용자는 Terraform·인프라를 배우는 중이다. 한 번에 다 하지 말고 한 단계씩 진행한다.
- 단계마다 무엇을 했고 왜 했는지 3줄 이내로 설명하고, 시험에 나올 만한 개념이면 이름을 짚어 준다.
- 사용자의 결과 확인을 받은 뒤 다음 단계로 넘어간다.

## 통과 조건 (코드 변경마다)
1. `terraform fmt -check`
2. `terraform validate`
3. `terraform plan`을 사람이 읽고 예상과 같은지 확인
4. 정적 분석(`trivy config`)에서 새 HIGH 이상이 없거나, 남긴 이유를 적는다

## 금지
- API 키, 비밀번호, 실제 tfvars 값을 대화나 코드, 캡처에 넣지 않는다
- `*.tfstate`, `terraform.tfvars`, `.env`를 커밋하지 않는다
- 실제 개인정보를 쓰지 않는다

## 기록
- AI 결과가 틀렸던 경우는 `ai-log.md`에 바로 적는다 (무엇이 틀렸고 어떻게 알았는지)
