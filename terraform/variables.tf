variable "api_url" {
  description = "CloudStack API 엔드포인트"
  type        = string
  default     = "https://dku.kloud.zone/client/api"
}

variable "api_key" {
  description = "API Key. 우측 상단 프로필 > 사용자 상세 > API 키 생성"
  type        = string
  sensitive   = true
}

variable "secret_key" {
  description = "Secret Key"
  type        = string
  sensitive   = true
}

variable "name_prefix" {
  description = "학번. 자원 이름 접미사로 쓴다 (예: lb-20241234)"
  type        = string
}

# ── 네트워크 (W1·W3 Isolated Network 관례) ───────────────────
variable "network_cidr" {
  description = "격리 네트워크 대역"
  type        = string
  default     = "192.168.0.0/24"
}

variable "network_gateway" {
  description = "격리 네트워크 게이트웨이 (가상 라우터)"
  type        = string
  default     = "192.168.0.1"
}

# 노트북의 VPN 주소는 10.8.0.x지만 방화벽에는 10.0.0.10으로 도착한다 (중간에서 출발지 주소 변환, nginx 로그로 확인).
# 그래서 W1 실습 값(10.8.0.0/24) 대신 실제 도착 주소 하나만 허용한다.
variable "vpn_cidr" {
  description = "VPN 접속이 방화벽에 도착할 때의 출발지 주소. 인바운드 방화벽에서 이 주소만 허용한다"
  type        = string
  default     = "10.0.0.10/32"

  validation {
    condition     = can(cidrhost(var.vpn_cidr, 0)) && try(tonumber(split("/", var.vpn_cidr)[1]) >= 24, false)
    error_message = "vpn_cidr는 /24보다 넓게 열 수 없다 (0.0.0.0/0 금지)."
  }
}

# ── 고정 IP (lb .20, .21 / web .10, .11 / cache .30 / db .40) ──────
variable "lb_ip_start" {
  description = "첫 번째 LB 사설 IP의 끝자리. 다음 서버는 1씩 커진다 (.20, .21)"
  type        = number
  default     = 20
}

variable "web_ip_start" {
  description = "첫 번째 web 서버 사설 IP의 끝자리. 다음 서버는 1씩 커진다 (.10, .11, .12)"
  type        = number
  default     = 10
}

variable "cache_ip_host" {
  description = "cache 서버 사설 IP의 끝자리"
  type        = number
  default     = 30
}

variable "db_ip_host" {
  description = "db 서버 사설 IP의 끝자리"
  type        = number
  default     = 40
}

variable "monitor_ip_host" {
  description = "monitor 서버 사설 IP의 끝자리"
  type        = number
  default     = 50
}

variable "lb_ssh_public_port" {
  description = "첫 번째 LB의 SSH 공용 포트. 다음 LB는 1씩 커진다 (2220 → lb-1, 2221 → lb-2)"
  type        = number
  default     = 2220
}

# ── 규모 ──────────────────────────────────────────────────────
variable "lb_count" {
  description = "LB 대수"
  type        = number
  default     = 2

  validation {
    condition     = var.lb_count >= 1 && var.lb_count <= 2
    error_message = "lb_count는 1~2만 가능하다 (SPEC §6의 최대 구성)."
  }
}

variable "web_count" {
  description = "웹 서버 대수"
  type        = number
  default     = 3 # S2 성장 시나리오에서 2 → 3 (scenarios/S2-growth.md)

  validation {
    condition     = var.web_count >= 1 && var.web_count <= 3
    error_message = "web_count는 1~3만 가능하다 (SPEC §6의 최대 구성)."
  }
}

# ── 비밀번호 ──────────────────────────────────────────────────
# 기본값을 두지 않는다. terraform.tfvars에만 적는다 (scripts/add-passwords.sh가 무작위 값을 만들어 넣는다).
# 설정 파일·SQL에 그대로 들어가므로 영문과 숫자만 허용한다.
variable "vm_password" {
  description = "ubuntu 계정 비밀번호 (클라우드 콘솔 비상 접속용, SSH로는 못 쓴다)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{12,}$", var.vm_password))
    error_message = "vm_password는 영문과 숫자로 12자 이상이어야 한다."
  }
}

variable "redis_password" {
  description = "cache(Redis) 접속 비밀번호"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{12,}$", var.redis_password))
    error_message = "redis_password는 영문과 숫자로 12자 이상이어야 한다."
  }
}

variable "db_password" {
  description = "db(MariaDB) compat 계정 비밀번호"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{12,}$", var.db_password))
    error_message = "db_password는 영문과 숫자로 12자 이상이어야 한다."
  }
}

# ── VM 접속 ───────────────────────────────────────────────────

variable "extra_ssh_authorized_keys" {
  description = "SSH 접속에 쓸 공개키 목록. 비밀번호 로그인을 껐으므로 1개 이상 필요하다"
  type        = list(string)

  validation {
    condition     = length(var.extra_ssh_authorized_keys) > 0 && alltrue([for k in var.extra_ssh_authorized_keys : can(regex("^(ssh-|ecdsa-)", k))])
    error_message = "공개키(.pub 파일 내용)를 1개 이상 넣어야 한다. 없으면 서버에 SSH로 들어갈 수 없다."
  }
}
