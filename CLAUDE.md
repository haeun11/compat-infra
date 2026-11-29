# AI 작업 규칙

이 저장소에서 AI(Claude)가 따르는 규칙이다. 사전에 정해 두고 그 안에서만 작업한다.

## 기준
- 설계 기준은 `docs/SPEC.md`다. 스펙에 없는 구성은 먼저 사람에게 묻고 스펙을 고친 뒤 만든다.
- 자원 합계는 계정 한도(8 vCPU · 16GB · VM 8대)를 넘지 않는다.
- Terraform provider는 `cloudstack/cloudstack ~> 0.5.0`으로 고정한다 (수업 W9 기준).

## 역할 분담
- AI: 코드·설정 파일 작성, 오류 해석, 문서 초안
- 사람: `terraform plan` 결과를 직접 읽고 `apply`·`destroy`를 실행한다. AI는 apply를 실행하지 않는다.
- 사람: Git 커밋, 우선순위·시나리오 같은 판단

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
