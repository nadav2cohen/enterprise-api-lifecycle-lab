variable "name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_id" {
  type = string
}

variable "environments" {
  description = "API Center environments keyed by resource name."
  type = map(object({
    title                   = string
    description             = string
    kind                    = string
    management_portal_uri   = string
    developer_portal_uri    = string
    onboarding_instructions = string
  }))
  default = {}

  validation {
    condition     = alltrue([for e in values(var.environments) : contains(["development", "testing", "staging", "production"], e.kind)])
    error_message = "kind must be development, testing, staging or production."
  }
}

variable "metadata_schemas" {
  description = "Custom metadata: name => { schema (JSON Schema as a JSON string), assigned_to = [{ entity, required }] }."
  type = map(object({
    schema = string
    assigned_to = list(object({
      entity   = string
      required = bool
    }))
  }))
  default = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}

variable "api_sources" {
  description = <<-EOT
    API Management instances synchronized into the inventory (API Center "integrations", Phase 10). Key = integration name.
    The service's system identity gets API Management Service Reader on each instance. Free plan: at most 1 source.
  EOT
  type = map(object({
    apim_id              = string
    environment_key      = string                     # key of var.environments the synchronized APIs are deployed to
    lifecycle_stage      = string                     # design, development, testing, preview, production, deprecated, retired
    import_specification = optional(string, "always") # always | ondemand | never
  }))
  default = {}
}
