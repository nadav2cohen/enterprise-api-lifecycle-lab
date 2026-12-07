variable "name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "publisher_name" {
  type = string
}

variable "publisher_email" {
  type = string
}

variable "sku_name" {
  description = "APIM SKU and capacity, e.g. Developer_1 (ADR-003)."
  type        = string
  default     = "Developer_1"
}

variable "min_api_version" {
  description = "Minimum control-plane API version accepted by the service (blocks legacy API versions)."
  type        = string
  default     = "2021-08-01"
}

variable "app_insights_id" {
  type = string
}

variable "app_insights_connection_string" {
  type      = string
  sensitive = true
}

variable "sampling_percentage" {
  type    = number
  default = 100
}

variable "log_analytics_workspace_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
