terraform {
  backend "azurerm" {
    resource_group_name  = "rg-terraform-state"
    storage_account_name = "devsecopstfstate"   # from terraform/bootstrap/azure
    container_name       = "tfstate"
    key                  = "azure/prod/platform.tfstate"
    use_azuread_auth     = true
  }
}
