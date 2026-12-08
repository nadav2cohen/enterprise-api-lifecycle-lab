terraform {
  required_providers {
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.14"
    }
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}
