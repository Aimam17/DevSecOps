# GCP dev: Cloud KMS, VPC, private GKE, Artifact Registry, CI workload identity federation, backups bucket.
terraform {
  required_version = ">= 1.10"
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 6.0, < 8.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

module "governance" {
  source      = "../../../modules/shared/governance"
  project     = "devsecops"
  environment = "dev"
  cloud       = "gcp"
  owner       = var.owner
  cost_center = var.cost_center
}

resource "google_kms_key_ring" "this" {
  name     = "${module.governance.prefix}-platform"
  location = var.region
}

resource "google_kms_crypto_key" "this" {
  name            = "platform"
  key_ring        = google_kms_key_ring.this.id
  rotation_period = "7776000s"
  lifecycle { prevent_destroy = true }
}

module "vpc" {
  source        = "../../../modules/gcp/vpc"
  project_id    = var.project_id
  name          = module.governance.prefix
  region        = var.region
  cidr          = "10.160.0.0/20"
  pods_cidr     = "10.170.0.0/16"
  services_cidr = "10.180.0.0/20"
}

module "gke" {
  source              = "../../../modules/gcp/gke"
  project_id          = var.project_id
  name                = "${module.governance.prefix}-gke"
  region              = var.region
  network_id          = module.vpc.network_id
  subnetwork_id       = module.vpc.subnetwork_id
  kms_key_id          = google_kms_crypto_key.this.id
  spot                = true
  min_nodes           = 1
  max_nodes           = 4
  deletion_protection = false
  labels              = module.governance.labels
}

module "registry" {
  source     = "../../../modules/gcp/artifact-registry"
  project_id = var.project_id
  location   = "us"
  name       = "apps-dev"
  kms_key_id = google_kms_crypto_key.this.id
  labels     = module.governance.labels
}

module "ci_identity" {
  source             = "../../../modules/gcp/iam"
  project_id         = var.project_id
  pool_id            = "ci-pipelines-dev"
  service_account_id = "ci-deployer-dev"
  github_repository  = "Aimam17/DevSecOps"
}

module "backups" {
  source     = "../../../modules/gcp/storage"
  project_id = var.project_id
  name       = "${var.project_id}-velero-dev"
  location   = var.region
  kms_key_id = google_kms_crypto_key.this.id
  labels     = module.governance.labels
}

output "cluster_name" { value = module.gke.cluster_name }
output "registry" { value = module.registry.repository }
output "workload_identity_provider" { value = module.ci_identity.workload_identity_provider }
