# Shared layer: Log Analytics, App Service plan (shared by DEV and PROD apps, ADR-005), API Center.
# Resource groups and Terraform state are created by scripts/setup/bootstrap-azure.sh (ADR-014).

data "azurerm_client_config" "current" {}

module "naming" {
  source          = "../modules/naming"
  prefix          = var.prefix
  suffix          = var.suffix
  subscription_id = data.azurerm_client_config.current.subscription_id
}

locals {
  n = module.naming.shared
  tags = {
    project     = "enterprise-api-lifecycle-lab"
    purpose     = "api-lifecycle-demo"
    cost-class  = "lab"
    owner       = var.owner_tag
    environment = "shared"
    managed-by  = "terraform"
  }

  apim_ids = {
    for env, name in module.naming.apim_name :
    env => "/subscriptions/${data.azurerm_client_config.current.subscription_id}/resourceGroups/${module.naming.rg_name[env]}/providers/Microsoft.ApiManagement/service/${name}"
  }
}

data "azurerm_resource_group" "shared" {
  name = local.n.resource_group
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = local.n.log_analytics
  location            = var.location
  resource_group_name = data.azurerm_resource_group.shared.name
  sku                 = "PerGB2018"
  retention_in_days   = var.log_analytics_retention_days
  daily_quota_gb      = var.log_analytics_daily_quota_gb
  tags                = local.tags
}

resource "azurerm_service_plan" "this" {
  name                = local.n.service_plan
  location            = coalesce(var.app_service_location, var.location)
  resource_group_name = data.azurerm_resource_group.shared.name
  os_type             = "Linux"
  sku_name            = var.app_service_plan_sku
  tags                = local.tags
}

module "api_center" {
  source            = "../modules/api-center"
  name              = local.n.api_center
  location          = var.location
  resource_group_id = data.azurerm_resource_group.shared.id
  tags              = local.tags

  environments = {
    dev = {
      title                   = "Development"
      description             = "DEV API Management instance (APIOps target before promotion)."
      kind                    = "development"
      management_portal_uri   = "https://portal.azure.com/#resource${local.apim_ids.dev}/overview"
      developer_portal_uri    = "https://${module.naming.apim_name.dev}.developer.azure-api.net"
      onboarding_instructions = "Sign in to the DEV developer portal, subscribe to the Orders product and request a JWT for the Orders API audience."
    }
    prod = {
      title                   = "Production (simulated)"
      description             = "Simulated PROD API Management instance; changes arrive only through approved promotion."
      kind                    = "production"
      management_portal_uri   = "https://portal.azure.com/#resource${local.apim_ids.prod}/overview"
      developer_portal_uri    = "https://${module.naming.apim_name.prod}.developer.azure-api.net"
      onboarding_instructions = "Request access through the PROD developer portal; subscriptions require approval."
    }
  }

  # Runtime inventory: APIM PROD only (ADR-004 — Free plan allows one source). DEV and design-stage APIs come from Git.
  api_sources = {
    apim-prod = {
      apim_id         = local.apim_ids.prod
      environment_key = "prod"
      lifecycle_stage = "production"
    }
  }

  metadata_schemas = {
    business-owner = {
      schema      = jsonencode({ type = "string", title = "Business owner", description = "Accountable business owner (team or person)." })
      assigned_to = [{ entity = "api", required = false }]
    }
    data-classification = {
      schema = jsonencode({
        type  = "string"
        title = "Data classification"
        oneOf = [
          { const = "public", description = "" },
          { const = "internal", description = "" },
          { const = "confidential", description = "" },
        ]
      })
      assigned_to = [{ entity = "api", required = false }]
    }
    api-audience = {
      schema = jsonencode({
        type  = "string"
        title = "API audience"
        oneOf = [
          { const = "internal", description = "" },
          { const = "partner", description = "" },
          { const = "public", description = "" },
        ]
      })
      assigned_to = [{ entity = "api", required = false }]
    }
  }
}
