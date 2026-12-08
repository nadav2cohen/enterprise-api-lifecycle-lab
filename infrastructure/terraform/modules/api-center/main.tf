# Azure API Center (Free plan) via AzAPI - azurerm has no API Center resources (ADR-004).
# Terraform owns the service, environments and metadata schemas; catalog entries (APIs, versions,
# definitions, deployments) are registered by CI from Git or synchronized from APIM PROD.

locals {
  api_version = "2024-03-01"
}

resource "azapi_resource" "service" {
  type      = "Microsoft.ApiCenter/services@${local.api_version}"
  name      = var.name
  parent_id = var.resource_group_id
  location  = var.location
  tags      = var.tags

  identity {
    type = "SystemAssigned"
  }

  # api-version 2024-03-01 has no sku property: new services are created on the Free plan.
  # An upgrade to Standard is a Portal/billing action (doc 09).
  body = {
    properties = {}
  }
}

# The "default" workspace is created automatically with the service.
locals {
  workspace_id = "${azapi_resource.service.id}/workspaces/default"
}

resource "azapi_resource" "environment" {
  for_each = var.environments

  type      = "Microsoft.ApiCenter/services/workspaces/environments@${local.api_version}"
  name      = each.key
  parent_id = local.workspace_id

  body = {
    properties = {
      title       = each.value.title
      description = each.value.description
      kind        = each.value.kind
      server = {
        # Canonical value: an APIM integration rewrites "Azure API Management" to this on its target environment (J-10.1).
        type                = "azure-api-management"
        managementPortalUri = [each.value.management_portal_uri]
      }
      onboarding = {
        developerPortalUri = [each.value.developer_portal_uri]
        instructions       = each.value.onboarding_instructions
      }
    }
  }
}

resource "azapi_resource" "metadata_schema" {
  for_each = var.metadata_schemas

  type      = "Microsoft.ApiCenter/services/metadataSchemas@${local.api_version}"
  name      = each.key
  parent_id = azapi_resource.service.id

  body = {
    properties = {
      schema = each.value.schema
      assignedTo = [for a in each.value.assigned_to : {
        entity     = a.entity
        required   = a.required
        deprecated = false
      }]
    }
  }
}

# APIM -> API Center synchronization (one-way). Uses the preview api-version: apiSources do not exist in 2024-03-01.
resource "azurerm_role_assignment" "apim_reader" {
  for_each = var.api_sources

  scope                = each.value.apim_id
  role_definition_name = "API Management Service Reader Role"
  principal_id         = azapi_resource.service.identity[0].principal_id
  principal_type       = "ServicePrincipal"
  description          = "API Center ${var.name}: read APIs for integration ${each.key}"
}

resource "azapi_resource" "api_source" {
  for_each = var.api_sources

  type      = "Microsoft.ApiCenter/services/workspaces/apiSources@2024-06-01-preview"
  name      = each.key
  parent_id = local.workspace_id

  body = {
    properties = {
      importSpecification = each.value.import_specification
      # Service-relative ID: the API rejects a full ARM ID ("correct format is /workspaces/{0}/environments/{1}", J-10.1).
      targetEnvironmentId  = "/workspaces/default/environments/${each.value.environment_key}"
      targetLifecycleStage = each.value.lifecycle_stage
      azureApiManagementSource = {
        resourceId = each.value.apim_id
      }
    }
  }
  response_export_values = ["properties.linkState"]

  # RBAC propagation: the link validates access to APIM when it is created.
  depends_on = [azurerm_role_assignment.apim_reader, azapi_resource.environment]
}
