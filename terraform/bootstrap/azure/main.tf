# One-time bootstrap: resource group + storage account for Terraform state (Entra ID auth, no shared keys).
terraform {
  required_version = ">= 1.10"
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  storage_use_azuread = true
}

variable "location" {
  type    = string
  default = "eastus2"
}
variable "storage_account_name" { type = string }

resource "azurerm_resource_group" "state" {
  name     = "rg-terraform-state"
  location = var.location
}

module "state" {
  source                = "../../modules/azure/storage"
  name                  = var.storage_account_name
  location              = var.location
  resource_group_name   = azurerm_resource_group.state.name
  containers            = ["tfstate"]
  public_network_access = true # runners need access; restrict with network rules / private runners
}

output "storage_account" { value = module.state.name }
