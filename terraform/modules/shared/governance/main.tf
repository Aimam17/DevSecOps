# Standard tags/labels every resource carries (cost allocation, ownership, data classification) and a
# naming convention. Provider-free so AWS, Azure and GCP stacks all consume it.
terraform {
  required_version = ">= 1.10"
}

variable "project" { type = string }
variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "qa", "prod"], var.environment)
    error_message = "environment must be dev, qa or prod"
  }
}
variable "cloud" {
  type = string
  validation {
    condition     = contains(["aws", "azure", "gcp"], var.cloud)
    error_message = "cloud must be aws, azure or gcp"
  }
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "data_classification" {
  type    = string
  default = "internal"
  validation {
    condition     = contains(["public", "internal", "confidential", "restricted"], var.data_classification)
    error_message = "data_classification must be public, internal, confidential or restricted"
  }
}

locals {
  tags = {
    project             = var.project
    environment         = var.environment
    cloud               = var.cloud
    owner               = var.owner
    cost-center         = var.cost_center
    data-classification = var.data_classification
    managed-by          = "terraform"
    repository          = "github.com/Aimam17/DevSecOps"
  }
  # GCP labels: lowercase, [a-z0-9_-], max 63 chars.
  labels = { for k, v in local.tags : replace(lower(k), "/[^a-z0-9_-]/", "_") => substr(replace(lower(v), "/[^a-z0-9_-]/", "_"), 0, 63) }
}

output "tags" { value = local.tags }
output "labels" { value = local.labels }
output "prefix" { value = "${var.project}-${var.environment}" }
