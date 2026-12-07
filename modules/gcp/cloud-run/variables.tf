# ========================================
# プロジェクトとリージョン設定
# ========================================

variable "project_id" {
  description = "Google Cloud Project ID where resources will be created"
  type        = string
}

variable "region" {
  description = "Google Cloud region for Cloud Run service"
  type        = string
  default     = "asia-northeast1"
}

variable "service_name" {
  description = "Name of the Cloud Run service"
  type        = string
  default     = "basemachina-bridge"
}

# ========================================
# Bridge環境変数
# ========================================

variable "tenant_id" {
  description = "Tenant ID for authentication"
  type        = string
  sensitive   = true
}

variable "techsupport_oidc_jwks_url" {
  description = "OIDC JWKS URL for BaseMachina Tech-Support authentication (optional). Must be set together with techsupport_oidc_issuer and techsupport_org_id."
  type        = string
  default     = null

  validation {
    condition     = var.techsupport_oidc_jwks_url == null || can(regex("^https://.+", var.techsupport_oidc_jwks_url))
    error_message = "techsupport_oidc_jwks_url must start with https://"
  }
}

variable "techsupport_oidc_issuer" {
  description = "Expected OIDC issuer (iss) for BaseMachina Tech-Support authentication (optional). Must be set together with techsupport_oidc_jwks_url and techsupport_org_id."
  type        = string
  default     = null

  validation {
    condition     = var.techsupport_oidc_issuer == null || (length(trimspace(var.techsupport_oidc_issuer)) > 0 && var.techsupport_oidc_issuer != "basemachina.com")
    error_message = "techsupport_oidc_issuer must be non-empty and must not collide with basemachina.com"
  }
}

variable "techsupport_oidc_audience" {
  description = "Expected OIDC audience (aud) for BaseMachina Tech-Support authentication (used only when techsupport_oidc_* is configured)."
  type        = string
  default     = "basemachina-bridge"

  validation {
    condition     = length(trimspace(var.techsupport_oidc_audience)) > 0
    error_message = "techsupport_oidc_audience must be non-empty"
  }
}

variable "techsupport_org_id" {
  description = "Allowed BaseMachina Tech-Support organization ID (optional). Must be set together with techsupport_oidc_jwks_url and techsupport_oidc_issuer."
  type        = string
  default     = null
  sensitive   = true

  validation {
    condition     = var.techsupport_org_id == null || length(trimspace(var.techsupport_org_id)) > 0
    error_message = "techsupport_org_id must be non-empty when set"
  }
}

variable "allowed_target_hosts" {
  description = "Allowlist of connection targets for Bridge (optional). Each entry is a host, host:port, wildcard domain (*.example.com), IP address, or CIDR. An empty list allows any target. Requires Bridge 1.2.23 or later; older images ignore this setting."
  type        = list(string)
  default     = []
  nullable    = false

  validation {
    condition     = alltrue([for h in var.allowed_target_hosts : length(h) > 0 && !can(regex("://|,|\\s", h))])
    error_message = "Each allowed_target_hosts entry must be non-empty and must not contain a scheme (://), a comma, or whitespace"
  }
}

variable "block_link_local" {
  description = "Whether Bridge rejects connections to link-local addresses (169.254.0.0/16, fe80::/10) and cloud metadata endpoints. Requires Bridge 1.2.23 or later; older images ignore this setting."
  type        = bool
  default     = true
  nullable    = false
}

variable "block_loopback" {
  description = "Whether Bridge rejects connections to loopback and unspecified addresses (127.0.0.0/8, ::1, 0.0.0.0/8, ::). The built-in connection check server is exempt. Requires Bridge 1.2.23 or later; older images ignore this setting."
  type        = bool
  default     = false
  nullable    = false
}

variable "fetch_interval" {
  description = "Interval for fetching public keys (e.g., 1h, 30m)"
  type        = string
  default     = "1h"
}

variable "fetch_timeout" {
  description = "Timeout for fetching public keys (e.g., 10s, 30s)"
  type        = string
  default     = "10s"
}

variable "port" {
  description = "Container port number (cannot be 4321). Cloud Run automatically sets PORT environment variable to this value."
  type        = number
  default     = 8080

  validation {
    condition     = var.port != 4321
    error_message = "Port 4321 is not allowed"
  }
}

# ========================================
# リソース設定
# ========================================

variable "bridge_image_tag" {
  description = "Bridge container image tag (default: latest). Specify a specific version like 'v1.0.0' if needed."
  type        = string
  default     = "latest"
}

variable "cpu" {
  description = "CPU allocation for Cloud Run service (e.g., '1', '2', '4')"
  type        = string
  default     = "1"
}

variable "memory" {
  description = "Memory allocation for Cloud Run service (e.g., '512Mi', '1Gi', '2Gi')"
  type        = string
  default     = "512Mi"
}

variable "min_instances" {
  description = "Minimum number of instances"
  type        = number
  default     = 0
}

variable "max_instances" {
  description = "Maximum number of instances"
  type        = number
  default     = 10
}

# ========================================
# VPCネットワーク設定
# ========================================

variable "vpc_connector_id" {
  description = "VPC Access Connector ID for Cloud SQL connection (optional, uses Direct VPC Egress if not specified)"
  type        = string
  default     = null
}

variable "vpc_egress" {
  description = "VPC egress setting (ALL_TRAFFIC or PRIVATE_RANGES_ONLY)"
  type        = string
  default     = "PRIVATE_RANGES_ONLY"

  validation {
    condition     = contains(["ALL_TRAFFIC", "PRIVATE_RANGES_ONLY"], var.vpc_egress)
    error_message = "VPC egress must be either 'ALL_TRAFFIC' or 'PRIVATE_RANGES_ONLY'"
  }
}

variable "vpc_network_id" {
  description = "VPC network ID for Direct VPC Egress (optional, required if using Direct VPC Egress)"
  type        = string
  default     = null
}

variable "vpc_subnetwork_id" {
  description = "VPC subnetwork ID for Direct VPC Egress (optional, required if using Direct VPC Egress)"
  type        = string
  default     = null
}

# ========================================
# Load Balancerとドメイン設定
# ========================================

variable "domain_name" {
  description = "Custom domain name for the Bridge (optional, required for HTTPS)"
  type        = string
  default     = null
}

variable "enable_https_redirect" {
  description = "Enable HTTP to HTTPS redirect"
  type        = bool
  default     = true
}

variable "enable_cloud_armor" {
  description = "Enable Cloud Armor security policy"
  type        = bool
  default     = true
}

variable "allowed_ip_ranges" {
  description = "Additional IP ranges allowed to access the service. BaseMachina IP (34.85.43.93/32) is automatically included unless '*' is specified to allow all IPs."
  type        = list(string)
  default     = []
}

# ========================================
# Cloud DNS設定
# ========================================

variable "dns_zone_name" {
  description = "Cloud DNS Managed Zone name (optional, required for DNS record creation)"
  type        = string
  default     = null
}

# ========================================
# ラベル管理
# ========================================

variable "labels" {
  description = "Labels to apply to all resources"
  type        = map(string)
  default     = {}
}
