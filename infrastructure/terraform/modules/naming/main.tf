# Single source of truth for resource names. Shared and environment roots both call this module, so
# environment roots can reference shared resources by deterministic ID without reading another state file.

variable "prefix" {
  description = "Workload prefix, e.g. api-lifecycle."
  type        = string
}

variable "suffix" {
  description = "Short unique suffix for globally unique names (4-6 lowercase alphanumerics)."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{4,6}$", var.suffix))
    error_message = "suffix must be 4-6 lowercase alphanumerics."
  }
}

variable "environment" {
  description = "Environment name (dev, prod) or null for shared-only names."
  type        = string
  default     = null
}

variable "subscription_id" {
  description = "Subscription ID, used to build deterministic resource IDs."
  type        = string
}

locals {
  p = var.prefix
  s = var.suffix
  e = var.environment

  rg_shared = "rg-${local.p}-shared"
  law       = "law-${local.p}-${local.s}"
  asp       = "asp-${local.p}-${local.s}"
  apic      = "apic-${local.p}-${local.s}"

  rg_base = "/subscriptions/${var.subscription_id}/resourceGroups"
}

output "shared" {
  description = "Names and deterministic IDs of shared resources."
  value = {
    resource_group = local.rg_shared
    log_analytics  = local.law
    service_plan   = local.asp
    api_center     = local.apic

    log_analytics_id = "${local.rg_base}/${local.rg_shared}/providers/Microsoft.OperationalInsights/workspaces/${local.law}"
    service_plan_id  = "${local.rg_base}/${local.rg_shared}/providers/Microsoft.Web/serverFarms/${local.asp}"
  }
}

output "environment" {
  description = "Names of per-environment resources (null when environment is not set)."
  value = local.e == null ? null : {
    resource_group = "rg-${local.p}-${local.e}"
    apim           = "apim-${local.p}-${local.e}-${local.s}"
    web_app        = "app-orders-api-${local.e}-${local.s}"
    app_insights   = "appi-orders-api-${local.e}-${local.s}"
    id_app_deploy  = "id-gh-app-${local.e}-${local.s}"
    id_apiops      = "id-gh-apiops-${local.e}-${local.s}"
  }
}

output "apim_name" {
  description = "APIM name for each environment (used by the shared root for API Center environments)."
  value       = { for env in ["dev", "prod"] : env => "apim-${local.p}-${env}-${local.s}" }
}

output "rg_name" {
  description = "Resource group name for each environment."
  value       = { for env in ["dev", "prod"] : env => "rg-${local.p}-${env}" }
}
