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

variable "log_analytics_retention_days" {
  type    = number
  default = 30
}

variable "log_analytics_daily_quota_gb" {
  description = "Daily ingestion cap (cost guard). -1 = unlimited."
  type        = number
  default     = 1
}

variable "app_service_plan_sku" {
  description = "App Service plan SKU (ADR-005)."
  type        = string
  default     = "B1"
}

variable "app_service_location" {
  description = "Region for the App Service plan and web apps; null = var.location (ADR-019)."
  type        = string
  default     = null
}
