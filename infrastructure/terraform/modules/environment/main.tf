# One complete runtime environment (DEV or simulated PROD). DEV and PROD roots call this module with
# different inputs only, so both environments are structurally identical.

module "naming" {
  source          = "../naming"
  prefix          = var.prefix
  suffix          = var.suffix
  environment     = var.environment
  subscription_id = var.subscription_id
}

locals {
  n      = module.naming.environment
  shared = module.naming.shared
  tags = merge(var.tags, {
    environment = var.environment
    managed-by  = "terraform"
  })
  github_subject = "${coalesce(var.github_oidc_subject_prefix, "repo:${var.github_repository}")}:environment:${var.environment}"
}

data "azurerm_resource_group" "this" {
  name = local.n.resource_group
}

module "monitoring" {
  source                     = "../monitoring"
  name                       = local.n.app_insights
  location                   = var.location
  resource_group_name        = data.azurerm_resource_group.this.name
  log_analytics_workspace_id = local.shared.log_analytics_id
  tags                       = local.tags
}

module "apim" {
  source                         = "../apim"
  name                           = local.n.apim
  location                       = var.location
  resource_group_name            = data.azurerm_resource_group.this.name
  publisher_name                 = var.apim_publisher_name
  publisher_email                = var.apim_publisher_email
  sku_name                       = var.apim_sku_name
  app_insights_id                = module.monitoring.id
  app_insights_connection_string = module.monitoring.connection_string
  log_analytics_workspace_id     = local.shared.log_analytics_id
  tags                           = local.tags
}

module "web_app" {
  source                         = "../web-app"
  name                           = local.n.web_app
  location                       = coalesce(var.app_service_location, var.location)
  resource_group_name            = data.azurerm_resource_group.this.name
  service_plan_id                = local.shared.service_plan_id
  allowed_ip_addresses           = module.apim.public_ip_addresses
  app_insights_connection_string = module.monitoring.connection_string
  aspnetcore_environment         = var.aspnetcore_environment
  swagger_ui_enabled             = var.swagger_ui_enabled
  log_analytics_workspace_id     = local.shared.log_analytics_id
  tags                           = local.tags
}

# CI/CD identities (GitHub environment = var.environment; protected by environment rules in GitHub).
module "id_app_deploy" {
  source              = "../github-oidc-identity"
  name                = local.n.id_app_deploy
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name
  federated_subjects  = { "gh-environment-${var.environment}" = local.github_subject }
  role_assignments = {
    web-app = { role = "Website Contributor", scope = module.web_app.id }
    # Read-only: deploy-app.sh verifies the rollout through the HealthCheckStatus metric (the app only accepts APIM traffic).
    web-app-metrics = { role = "Monitoring Reader", scope = module.web_app.id }
  }
  tags = local.tags
}

module "id_apiops" {
  source              = "../github-oidc-identity"
  name                = local.n.id_apiops
  location            = var.location
  resource_group_name = data.azurerm_resource_group.this.name
  federated_subjects  = { "gh-environment-${var.environment}" = local.github_subject }
  role_assignments = {
    apim = { role = "API Management Service Contributor", scope = module.apim.id }
    # Read-only: the APIOps CLI pre-flight check reads the resource group before every extract/publish (Phase 9, J-9.2).
    resource-group = { role = "Reader", scope = data.azurerm_resource_group.this.id }
  }
  tags = local.tags
}
