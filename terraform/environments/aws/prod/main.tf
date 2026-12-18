# AWS prod: KMS -> VPC -> EKS -> ECR, tagged by the shared governance module.
terraform {
  required_version = ">= 1.10"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags { tags = module.governance.tags }
}

module "governance" {
  source      = "../../../modules/shared/governance"
  project     = "devsecops"
  environment = "prod"
  cloud       = "aws"
  owner       = var.owner
  cost_center = var.cost_center
}

module "kms" {
  source             = "../../../modules/aws/kms"
  name               = "${module.governance.prefix}-platform"
  service_principals = ["logs.amazonaws.com", "eks.amazonaws.com", "ecr.amazonaws.com", "s3.amazonaws.com"]
}

module "vpc" {
  source             = "../../../modules/aws/vpc"
  name               = module.governance.prefix
  cidr               = "10.30.0.0/16"
  single_nat_gateway = false
  kms_key_arn        = module.kms.key_arn
}

module "eks" {
  source             = "../../../modules/aws/eks"
  name               = "${module.governance.prefix}-eks"
  private_subnet_ids = module.vpc.private_subnet_ids
  kms_key_arn        = module.kms.key_arn
  spot               = false
  min_nodes          = 3
  max_nodes          = 12
  admin_role_arns    = var.cluster_admin_role_arns
}

module "ecr" {
  source       = "../../../modules/aws/ecr"
  repositories = ["sample-api"]
  kms_key_arn  = module.kms.key_arn
}

module "backups" {
  source      = "../../../modules/aws/s3"
  name        = "${module.governance.prefix}-velero-${var.account_suffix}"
  kms_key_arn = module.kms.key_arn
}

output "cluster_name" { value = module.eks.cluster_name }
output "ecr" { value = module.ecr.repository_urls }
