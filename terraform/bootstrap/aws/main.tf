# One-time bootstrap: encrypted, versioned Terraform state bucket with native S3 locking, plus the
# CI role Terraform plans/applies with (GitHub OIDC, protected environments only).
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" { region = var.region }

variable "region" {
  type    = string
  default = "us-east-1"
}
variable "state_bucket" { type = string }
variable "github_repository" {
  type    = string
  default = "Aimam17/DevSecOps"
}

module "kms" {
  source             = "../../modules/aws/kms"
  name               = "terraform-state"
  description        = "Terraform state encryption"
  service_principals = ["s3.amazonaws.com"]
}

module "state" {
  source      = "../../modules/aws/s3"
  name        = var.state_bucket
  kms_key_arn = module.kms.key_arn
}

module "ci_plan" {
  source            = "../../modules/aws/iam"
  role_name         = "terraform-plan"
  github_repository = var.github_repository
  allowed_subjects  = ["pull_request", "ref:refs/heads/*"]
  policy_arns       = ["arn:aws:iam::aws:policy/ReadOnlyAccess"]
}

module "ci_apply" {
  source            = "../../modules/aws/iam"
  role_name         = "terraform-apply"
  github_repository = var.github_repository
  allowed_subjects  = ["environment:aws-dev", "environment:aws-qa", "environment:aws-prod"]
  policy_arns       = ["arn:aws:iam::aws:policy/AdministratorAccess"] # scope down per account in production
}

output "state_bucket" { value = module.state.bucket }
output "plan_role_arn" { value = module.ci_plan.role_arn }
output "apply_role_arn" { value = module.ci_apply.role_arn }
