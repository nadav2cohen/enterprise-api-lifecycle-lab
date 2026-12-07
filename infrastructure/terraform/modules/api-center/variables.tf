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
