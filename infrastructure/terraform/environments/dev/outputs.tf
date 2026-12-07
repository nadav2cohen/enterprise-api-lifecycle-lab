output "apim_name" {
  value = module.environment.apim_name
}

output "apim_gateway_url" {
  value = module.environment.apim_gateway_url
}

output "apim_developer_portal_url" {
  value = module.environment.apim_developer_portal_url
}

output "apim_public_ip_addresses" {
  value = module.environment.apim_public_ip_addresses
}

output "web_app_name" {
  value = module.environment.web_app_name
}

output "web_app_hostname" {
  value = module.environment.web_app_hostname
}

output "github_variables" {
  description = "Set these as GitHub Environment variables (not secrets)."
  value       = module.environment.github_variables
}
