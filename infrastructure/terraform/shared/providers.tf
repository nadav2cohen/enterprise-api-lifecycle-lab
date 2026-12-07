# Authentication comes from the environment: Azure CLI locally (ARM_SUBSCRIPTION_ID / ARM_TENANT_ID exported by
# scripts/setup/lab-shell.sh), GitHub OIDC in CI (ARM_USE_OIDC=true, ARM_CLIENT_ID). No secrets in code.
provider "azurerm" {
  features {}
  storage_use_azuread             = true
  resource_provider_registrations = "none" # registered once by an administrator (doc 03 §3.1.2)
}

provider "azapi" {}
