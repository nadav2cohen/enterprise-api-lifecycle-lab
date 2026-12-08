output "id" {
  value = azapi_resource.service.id
}

output "name" {
  value = azapi_resource.service.name
}

output "principal_id" {
  description = "System-assigned identity (needs API Management Service Reader on the linked APIM for sync)."
  value       = azapi_resource.service.identity[0].principal_id
}

output "environment_ids" {
  value = { for k, e in azapi_resource.environment : k => e.id }
}

output "api_source_link_states" {
  value = { for k, s in azapi_resource.api_source : k => try(s.output.properties.linkState, null) }
}
