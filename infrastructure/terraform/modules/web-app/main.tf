# Linux web app for the Orders API. Inbound traffic is restricted to the APIM gateway IPs (ADR-006);
# the SCM (Kudu) site stays reachable for zip deployment from GitHub-hosted runners (Entra ID auth only,
# basic publishing credentials are disabled).

resource "azurerm_linux_web_app" "this" {
  name                = var.name
  location            = var.location
  resource_group_name = var.resource_group_name
  service_plan_id     = var.service_plan_id
  https_only          = true
  tags                = var.tags

  client_affinity_enabled                        = false
  ftp_publish_basic_authentication_enabled       = false
  webdeploy_publish_basic_authentication_enabled = false

  identity {
    type = "SystemAssigned"
  }

  site_config {
    always_on                         = true
    ftps_state                        = "Disabled"
    http2_enabled                     = true
    minimum_tls_version               = "1.2"
    scm_minimum_tls_version           = "1.2"
    health_check_path                 = "/health"
    health_check_eviction_time_in_min = 10

    application_stack {
      dotnet_version = var.dotnet_version
    }

    ip_restriction_default_action = var.restrict_inbound ? "Deny" : "Allow"

    dynamic "ip_restriction" {
      for_each = { for i, ip in var.allowed_ip_addresses : i => ip }
      content {
        name        = "allow-apim-${ip_restriction.key}"
        description = "API Management gateway"
        ip_address  = can(regex("/", ip_restriction.value)) ? ip_restriction.value : "${ip_restriction.value}/32"
        action      = "Allow"
        priority    = 100 + ip_restriction.key
      }
    }

    scm_use_main_ip_restriction       = false
    scm_ip_restriction_default_action = "Allow"
  }

  app_settings = merge({
    APPLICATIONINSIGHTS_CONNECTION_STRING = var.app_insights_connection_string
    ASPNETCORE_ENVIRONMENT                = var.aspnetcore_environment
    Features__SwaggerUi                   = tostring(var.swagger_ui_enabled)
  }, var.extra_app_settings)

  lifecycle {
    # Added by Azure when Application Insights is opened from the web app in the portal; not managed by Terraform.
    ignore_changes = [tags["hidden-link: /app-insights-resource-id"]]
  }
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  name                       = "to-log-analytics"
  target_resource_id         = azurerm_linux_web_app.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id
  # No log_analytics_destination_type: App Service always writes resource-specific tables (AppServiceHTTPLogs, ...)
  # and the API does not persist the property, so setting it causes a permanent plan diff.

  enabled_log {
    category_group = "allLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
