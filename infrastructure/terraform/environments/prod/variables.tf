variable "location" {
  description = "Azure region (ADR-001)."
  type        = string
  default     = "westeurope"
}

variable "prefix" {
  description = "Workload prefix used in resource names."
  type        = string
  default     = "api-lifecycle"
}

variable "suffix" {
  description = "Short unique suffix for globally unique names."
  type        = string
}

variable "owner_tag" {
  description = "Value of the owner tag."
  type        = string
}

variable "github_repository" {
  description = "<owner>/<repo> trusted by the OIDC federated credentials."
  type        = string
}

variable "github_oidc_subject_prefix" {
  description = "OIDC `sub` prefix (gh api repos/<owner>/<repo>/actions/oidc/customization/sub --jq .sub_claim_prefix). Null = repo:<owner>/<repo>."
  type        = string
  default     = null
}

variable "apim_publisher_name" {
  type    = string
  default = "API Lifecycle Lab"
}

variable "apim_publisher_email" {
  description = "APIM publisher / notification e-mail."
  type        = string
}

variable "apim_sku_name" {
  type    = string
  default = "Developer_1"
}

variable "app_service_location" {
  description = "Region for the App Service plan and web apps; null = var.location (ADR-019)."
  type        = string
  default     = null
}
