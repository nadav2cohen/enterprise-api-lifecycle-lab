variable "name" {
  type = string
}

variable "location" {
  type = string
}

variable "resource_group_name" {
  type = string
}

variable "federated_subjects" {
  description = "Map of federated credential name => exact GitHub OIDC subject, e.g. repo:<owner>/<repo>:environment:dev."
  type        = map(string)

  validation {
    condition     = alltrue([for s in values(var.federated_subjects) : can(regex("^repo:[^*]+$", s))])
    error_message = "Subjects must start with repo: and must not contain wildcards."
  }
}

variable "role_assignments" {
  description = "Map of static key => { role, scope }. Keys must be known at plan time."
  type = map(object({
    role  = string
    scope = string
  }))
  default = {}
}

variable "tags" {
  type    = map(string)
  default = {}
}
