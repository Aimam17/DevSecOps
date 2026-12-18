# Azure prod: resource group, Key Vault key (etcd encryption), Log Analytics, VNet, AKS, ACR, workload identity.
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
  features {
    key_vault { purge_soft_delete_on_destroy = false }
  }
  storage_use_azuread = true
}

data "azurerm_client_config" "current" {}

module "governance" {
  source      = "../../../modules/shared/governance"
  project     = "devsecops"
  environment = "prod"
  cloud       = "azure"
  owner       = var.owner
  cost_center = var.cost_center
}

resource "azurerm_resource_group" "this" {
  name     = "rg-${module.governance.prefix}"
  location = var.location
  tags     = module.governance.tags
}

resource "azurerm_key_vault" "this" {
  name                       = "kv-${module.governance.prefix}-${var.suffix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.this.name
  tenant_id                  = data.azurerm_client_config.current.tenant_id
  sku_name                   = "premium"
  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 90
  tags                       = module.governance.tags

  network_acls {
    default_action = "Deny"
    bypass         = "AzureServices"
    ip_rules       = var.runner_ip_ranges
  }
}

resource "azurerm_key_vault_key" "etcd" {
  name            = "aks-etcd"
  key_vault_id    = azurerm_key_vault.this.id
  key_type        = "RSA-HSM"
  key_size        = 2048
  key_opts        = ["encrypt", "decrypt", "wrapKey", "unwrapKey"]
  expiration_date = var.key_expiration
  rotation_policy {
    expire_after         = "P365D"
    notify_before_expiry = "P30D"
    automatic { time_before_expiry = "P30D" }
  }
}

resource "azurerm_log_analytics_workspace" "this" {
  name                = "log-${module.governance.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  retention_in_days   = 90
  tags                = module.governance.tags
}

module "vnet" {
  source              = "../../../modules/azure/vnet"
  name                = "vnet-${module.governance.prefix}"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  cidr                = "10.130.0.0/16"
  tags                = module.governance.tags
}

module "aks" {
  source                     = "../../../modules/azure/aks"
  name                       = "aks-${module.governance.prefix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.this.name
  subnet_id                  = module.vnet.aks_subnet_id
  min_nodes                  = 3
  max_nodes                  = 12
  admin_group_object_ids     = var.admin_group_object_ids
  kms_key_id                 = azurerm_key_vault_key.etcd.id
  log_analytics_workspace_id = azurerm_log_analytics_workspace.this.id
  tags                       = module.governance.tags
}

module "acr" {
  source                     = "../../../modules/azure/acr"
  name                       = "acr${replace(module.governance.prefix, "-", "")}${var.suffix}"
  location                   = var.location
  resource_group_name        = azurerm_resource_group.this.name
  private_endpoint_subnet_id = module.vnet.private_endpoint_subnet_id
  pull_principal_ids         = [module.aks.kubelet_identity_object_id]
  tags                       = module.governance.tags
}

module "sample_api_identity" {
  source              = "../../../modules/azure/identity"
  name                = "id-sample-api-prod"
  location            = var.location
  resource_group_name = azurerm_resource_group.this.name
  federated_subjects = {
    aks = { issuer = module.aks.oidc_issuer_url, subject = "system:serviceaccount:sample-api:sample-api" }
  }
  tags = module.governance.tags
}

output "cluster_name" { value = module.aks.cluster_name }
output "acr" { value = module.acr.login_server }
output "sample_api_client_id" { value = module.sample_api_identity.client_id }
