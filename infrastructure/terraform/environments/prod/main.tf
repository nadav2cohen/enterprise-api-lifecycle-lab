# PROD environment root. Requires the shared root to be applied first (Log Analytics, App Service plan).

data "azurerm_client_config" "current" {}

module "environment" {
  source = "../../modules/environment"

  environment                = "prod"
  subscription_id            = data.azurerm_client_config.current.subscription_id
  location                   = var.location
  app_service_location       = var.app_service_location
  prefix                     = var.prefix
  suffix                     = var.suffix
  github_repository          = var.github_repository
  github_oidc_subject_prefix = var.github_oidc_subject_prefix
  apim_publisher_name        = var.apim_publisher_name
  apim_publisher_email       = var.apim_publisher_email
  apim_sku_name              = var.apim_sku_name
  swagger_ui_enabled         = false

  tags = {
    project    = "enterprise-api-lifecycle-lab"
    purpose    = "api-lifecycle-demo"
    cost-class = "lab"
    owner      = var.owner_tag
  }
}
