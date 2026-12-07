output "log_analytics_workspace_id" {
  value = azurerm_log_analytics_workspace.this.id
}

output "log_analytics_workspace_name" {
  value = azurerm_log_analytics_workspace.this.name
}

output "service_plan_id" {
  value = azurerm_service_plan.this.id
}

output "api_center_name" {
  value = module.api_center.name
}

output "api_center_principal_id" {
  value = module.api_center.principal_id
}

output "naming_check" {
  description = "Deterministic IDs used by the environment roots must equal the real IDs."
  value = {
    log_analytics_id_matches = lower(azurerm_log_analytics_workspace.this.id) == lower(local.n.log_analytics_id)
    service_plan_id_matches  = lower(azurerm_service_plan.this.id) == lower(local.n.service_plan_id)
  }
}
