variable "environment" {
  description = "Environment name; also the GitHub Environment name used in the OIDC subject."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment must be dev or prod."
  }
}

variable "subscription_id" {
  type = string
}

variable "location" {
  type = string
}

variable "prefix" {
  type = string
}

variable "suffix" {
  type = string
}

variable "github_repository" {
  description = "<owner>/<repo>"
  type        = string
}

variable "apim_publisher_name" {
  type = string
}

variable "apim_publisher_email" {
  type = string
}

variable "apim_sku_name" {
  type    = string
  default = "Developer_1"
}

variable "aspnetcore_environment" {
  type    = string
  default = "Production"
}

variable "swagger_ui_enabled" {
  type    = bool
  default = false
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "app_service_location" {
  description = "Region for the App Service plan and web apps; null = var.location (ADR-019)."
  type        = string
  default     = null
}
