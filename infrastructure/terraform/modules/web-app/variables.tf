variable "name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "service_plan_id" {
  type = string
}

variable "dotnet_version" {
  type    = string
  default = "10.0"
}

variable "restrict_inbound" {
  description = "Deny all inbound traffic except allowed_ip_addresses (ADR-006)."
  type        = bool
  default     = true
}

variable "allowed_ip_addresses" {
  description = "Public IPs (or CIDRs) allowed to call the app when restrict_inbound is true."
  type        = list(string)
  default     = []
}

variable "app_insights_connection_string" {
  type      = string
  sensitive = true
}

variable "aspnetcore_environment" {
  type    = string
  default = "Production"
}

variable "swagger_ui_enabled" {
  type    = bool
  default = false
}

variable "extra_app_settings" {
  type    = map(string)
  default = {}
}

variable "log_analytics_workspace_id" {
  type = string
}

variable "tags" {
  type    = map(string)
  default = {}
}
