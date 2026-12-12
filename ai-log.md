# AI 활용 기록

| 날짜 | 무엇을 물었나 | AI 답 요약 | 확인 방법 | 맞았나/틀렸나 |
|---|---|---|---|---|
| 2026-11-29 | 격리 네트워크 + LB 단계 계획 | 격리 네트워크·공용 IP → LB VM → 포트포워딩(80)·방화벽(SSH만 VPN 대역) 순으로 제안. **Egress 규칙 없음** | W1 실습 자료(`_course/W1-env.txt` 7단계): 격리 네트워크는 Egress 기본 정책이 Deny | ❌ 틀림. Egress가 없으면 cloud-init의 apt 설치(nginx 등)가 실패한다. `cloudstack_egress_firewall`로 UDP 53·TCP 80/443·ICMP를 열도록 고침 (`terraform/network.tf`) |
| 2026-11-29 | 같은 계획의 인바운드 규칙 | 80번은 "포트포워딩으로 LB에 연결"만 적고 방화벽 규칙은 SSH에만 넣음 | W1 실습 자료: "포트포워딩과 방화벽은 둘 다 있어야 접속된다" | ❌ 틀림. 80번도 방화벽에서 막혀 서비스에 접속할 수 없다. `cloudstack_firewall`에 80·SSH 둘 다 VPN 대역(10.8.0.0/24)에서만 허용하도록 고침 |
| 2026-12-10 | 1단계 코드 작성 후 `terraform fmt -check -diff` 실행 | `-diff` 옵션을 붙여 실행 | 출력 확인 | ❌ 틀림. fmt는 `terraform.tfvars`도 검사하므로 diff에 API 키·시크릿 키 실제 값이 그대로 찍혀 AI 대화에 노출됐다. 조치: 키 재발급(사람), 이후 fmt 검사는 `-diff` 없이 실행하고 tfvars 내용은 출력하지 않는다 |
| 2026-12-12 | LB 80·2220번 접속 시간 초과 원인 | 앞서 AI가 수업 자료대로 방화벽 출처를 `10.8.0.0/24`로 작성했고, 진단 중에는 확인 후 이 값으로 되돌리자고 제안 | 방화벽 출처만 `10.0.0.0/8`로 넓혀 apply하니 HTTP 200. LB의 nginx `access.log`에 출발지가 전부 `10.0.0.10`으로 찍힘 | ❌ 틀림. VPN 접속의 출발지가 중간에서 바뀌어(Source NAT로 추정) `10.8.0.0/24`로는 막힌다. `vpn_cidr`를 `10.0.0.10/32`로 고침 (`terraform/variables.tf`, SPEC §5) |
| 2026-12-12 | web 2대 + LB 연결 코드 작성 | `replace_triggered_by`를 넣었으니 LB 설정이 바뀌면 LB VM이 자동으로 교체된다고 보고 작성 | `terraform plan`에서 LB가 교체가 아니라 `update in-place`로 나옴 | ❌ 틀림. 신호용 자원(`terraform_data.lb_config`)을 처음 만드는 때에는 교체가 일어나지 않는다. cloud-init은 첫 부팅 때만 실행되므로 그대로 apply하면 Nginx 설정이 들어가지 않는다. 이번 한 번만 `terraform plan -replace=cloudstack_instance.lb`로 교체하도록 고침 |
| 2026-12-12 | LB 2대 구성과 전체 서버 대수 산정 | 계정 한도를 vCPU·RAM·VM 대수만 따져 8대가 들어간다고 계산하고, plan이 정상이라 apply해도 된다고 안내 | `terraform apply`에서 `primary_storage ... is exceeded` 오류 (한도 120GB, 사용 120GB, 추가 요청 20GB). 조회 전용 data source로 VM 3대(디스크 60GB) 외에 데이터 디스크 2개가 더 있음을 확인 | ❌ 틀림. 디스크 한도를 빠뜨렸다. 서버마다 20GB라 8대면 160GB로 한도를 넘는다. `plan`은 계정 한도를 검사하지 않아 apply에서야 드러났다. lb-2는 만들어지지 않았고 서비스는 기존 구성으로 동작 중 (`evidence/06-lb2-apply-fail.txt`) |
