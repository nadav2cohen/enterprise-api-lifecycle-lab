output "resource_group_name" {
  value = data.azurerm_resource_group.this.name
}

output "apim_name" {
  value = module.apim.name
}

output "apim_gateway_url" {
  value = module.apim.gateway_url
}

output "apim_developer_portal_url" {
  value = module.apim.developer_portal_url
}

output "apim_public_ip_addresses" {
  value = module.apim.public_ip_addresses
}

output "apim_principal_id" {
  value = module.apim.principal_id
}

output "web_app_name" {
  value = module.web_app.name
}

output "web_app_hostname" {
  value = module.web_app.default_hostname
}

output "app_insights_name" {
  value = module.monitoring.name
}

output "github_variables" {
  description = "Values for the GitHub Environment variables (identifiers, not secrets)."
  value = {
    AZURE_CLIENT_ID_APP_DEPLOY = module.id_app_deploy.client_id
    AZURE_CLIENT_ID_APIOPS     = module.id_apiops.client_id
    APIM_NAME                  = module.apim.name
    APIM_RESOURCE_GROUP        = data.azurerm_resource_group.this.name
    WEB_APP_NAME               = module.web_app.name
    WEB_APP_RESOURCE_GROUP     = data.azurerm_resource_group.this.name
  }
}
