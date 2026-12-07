# API Management *service* only (ADR-007). APIs, products, policies, named values, backends and API-level
# diagnostics are owned by APIOps. The Application Insights logger and the service-level diagnostic are
# environment-bound and therefore Terraform-owned (ADR-016).

resource "azurerm_api_management" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  publisher_name      = var.publisher_name
  publisher_email     = var.publisher_email
  sku_name            = var.sku_name
  min_api_version     = var.min_api_version
  tags                = var.tags

  identity {
    type = "SystemAssigned"
  }

  # Developer tier provisioning takes 30-45 minutes.
  timeouts {
    create = "3h"
    update = "3h"
    delete = "3h"
  }
}

resource "azurerm_api_management_logger" "app_insights" {
  name                = "appinsights"
  api_management_name = azurerm_api_management.this.name
  resource_group_name = var.resource_group_name
  resource_id         = var.app_insights_id
  description         = "Application Insights logger (Terraform-owned, ADR-016)"

  application_insights {
    connection_string = var.app_insights_connection_string
  }
}

resource "azurerm_api_management_diagnostic" "app_insights" {
  identifier                = "applicationinsights"
  api_management_name       = azurerm_api_management.this.name
  resource_group_name       = var.resource_group_name
  api_management_logger_id  = azurerm_api_management_logger.app_insights.id
  sampling_percentage       = var.sampling_percentage
  always_log_errors         = true
  log_client_ip             = false
  verbosity                 = "information"
  http_correlation_protocol = "W3C"
  metrics_enabled           = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  name                           = "to-log-analytics"
  target_resource_id             = azurerm_api_management.this.id
  log_analytics_workspace_id     = var.log_analytics_workspace_id
  log_analytics_destination_type = "Dedicated"

  enabled_log {
    category_group = "allLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
