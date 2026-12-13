# 사용한 오픈소스

2026-12-13 기준. 버전은 서버와 PC에 설치된 것을, 라이선스는 패키지·저장소의 라이선스 파일을 확인해 적었다.
모두 수정하지 않고 설치해서 쓴다. 이 저장소에는 아래 프로그램의 소스 코드가 들어 있지 않다.

## 서버에 설치한 프로그램 (Ubuntu 24.04 LTS)
| 이름 | 버전 | 라이선스 | 쓰는 곳 | 출처 |
|---|---|---|---|---|
| Nginx | 1.24.0 | BSD-2-Clause | lb | https://nginx.org |
| Redis | 7.0.15 | BSD-3-Clause | cache | https://redis.io |
| MariaDB Server | 10.11.14 | GPL-2.0 | db | https://mariadb.org |
| Prometheus | 2.45.3 | Apache-2.0 | monitor | https://prometheus.io |
| Prometheus Node Exporter | 1.7.0 | Apache-2.0 | 모든 서버 | https://github.com/prometheus/node_exporter |
| Prometheus Blackbox Exporter | 0.24.0 | Apache-2.0 | monitor | https://github.com/prometheus/blackbox_exporter |
| Grafana | 13.4.0 | AGPL-3.0 | monitor | https://github.com/grafana/grafana |
| ufw | 0.36.2 | GPL-3.0 | 모든 서버 | https://launchpad.net/ufw |
| Python | 3.12.3 | PSF-2.0 | web | https://www.python.org |

## 앱 라이브러리 (app/requirements.txt, requirements-dev.txt)
| 이름 | 버전 | 라이선스 | 출처 |
|---|---|---|---|
| FastAPI | 0.168.0 | MIT | https://github.com/fastapi/fastapi |
| Uvicorn | 0.56.0 | BSD-3-Clause | https://github.com/encode/uvicorn |
| redis-py | 8.2.0 | MIT | https://github.com/redis/redis-py |
| PyMySQL | 1.2.4 | MIT | https://github.com/PyMySQL/PyMySQL |
| pytest (테스트용) | 9.2.0 | MIT | https://github.com/pytest-dev/pytest |
| HTTPX (테스트용) | 0.29.0 | BSD-3-Clause | https://github.com/encode/httpx |

함께 설치되는 라이브러리: annotated-doc, annotated-types, anyio, h11, pydantic, pydantic_core, typing-inspection(MIT),
click, idna, starlette(BSD-3-Clause), opentelemetry-api(Apache-2.0), typing_extensions(PSF-2.0)

## 배포·검사 도구 (PC와 GitHub Actions에서 실행, 제출물에 포함하지 않음)
| 이름 | 버전 | 라이선스 | 출처 |
|---|---|---|---|
| Terraform | 1.17.2 | BUSL-1.1 (오픈소스가 아닌 소스 공개 라이선스) | https://github.com/hashicorp/terraform |
| CloudStack Provider | 0.5.0 | Apache-2.0 | https://registry.terraform.io/providers/cloudstack/cloudstack |
| Trivy | 0.77.0 | Apache-2.0 | https://github.com/aquasecurity/trivy |
| Gitleaks | 8.30.1 | MIT | https://github.com/gitleaks/gitleaks |
| k6 | 2.4.0 | AGPL-3.0 | https://github.com/grafana/k6 |
| tflint | 0.66.0 | MPL-2.0 | https://github.com/terraform-linters/tflint |
| actions/checkout | v7 | MIT | https://github.com/actions/checkout |
| hashicorp/setup-terraform | v4 | MPL-2.0 | https://github.com/hashicorp/setup-terraform |
| terraform-linters/setup-tflint | v6 | MIT | https://github.com/terraform-linters/setup-tflint |
| aquasecurity/setup-trivy | v0.3.1 | Apache-2.0 | https://github.com/aquasecurity/setup-trivy |

## 조건이 있는 라이선스 확인
- **GPL (MariaDB, ufw):** 프로그램을 배포할 때 소스 공개 의무가 생긴다. 우리는 서버에 설치해 쓰기만 하고 배포하지 않는다.
- **AGPL (Grafana, k6):** 프로그램을 **수정해서** 네트워크로 제공하면 수정한 소스를 공개해야 한다. 우리는 수정하지 않았다.
- **BUSL (Terraform):** HashiCorp와 경쟁하는 제품을 만드는 데 쓸 수 없다. 과제 인프라 배포는 해당하지 않는다.
