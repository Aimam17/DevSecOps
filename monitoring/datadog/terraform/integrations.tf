# Cloud account integrations: read-only roles/identities Datadog assumes; IDs come from tfvars per tenant.
variable "aws_account_id" {
  type    = string
  default = ""
}
variable "azure_tenant_id" {
  type    = string
  default = ""
}
variable "azure_client_id" {
  type    = string
  default = ""
}
variable "gcp_service_account" {
  type    = string
  default = ""
}

resource "datadog_integration_aws_account" "this" {
  count          = var.aws_account_id != "" ? 1 : 0
  aws_account_id = var.aws_account_id
  aws_partition  = "aws"
  auth_config {
    aws_auth_config_role { role_name = "DatadogIntegrationRole" }
  }
  aws_regions { include_all = true }
  logs_config {
    lambda_forwarder {}
  }
  metrics_config {
    namespace_filters {}
  }
  resources_config {
    cloud_security_posture_management_collection = true
  }
  traces_config {
    xray_services {}
  }
}

resource "datadog_integration_azure" "this" {
  count       = var.azure_tenant_id != "" ? 1 : 0
  tenant_name = var.azure_tenant_id
  client_id   = var.azure_client_id
  # client_secret is read from TF_VAR_azure_client_secret (Vault), not stored here.
  client_secret               = var.azure_client_secret
  cspm_enabled                = true
  resource_collection_enabled = true
}

variable "azure_client_secret" {
  type      = string
  default   = ""
  sensitive = true
}

resource "datadog_integration_gcp_sts" "this" {
  count                              = var.gcp_service_account != "" ? 1 : 0
  client_email                       = var.gcp_service_account
  is_cspm_enabled                    = true
  is_security_command_center_enabled = true
  resource_collection_enabled        = true
}
