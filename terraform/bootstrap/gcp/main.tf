# One-time bootstrap: KMS key ring + key and a CMEK-encrypted, versioned state bucket.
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

variable "project_id" { type = string }
variable "region" {
  type    = string
  default = "us-central1"
}
variable "state_bucket" { type = string }

resource "google_kms_key_ring" "state" {
  name     = "terraform-state"
  location = var.region
}

resource "google_kms_crypto_key" "state" {
  name            = "terraform-state"
  key_ring        = google_kms_key_ring.state.id
  rotation_period = "7776000s"
  lifecycle { prevent_destroy = true }
}

data "google_storage_project_service_account" "gcs" {}

resource "google_kms_crypto_key_iam_member" "gcs" {
  crypto_key_id = google_kms_crypto_key.state.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${data.google_storage_project_service_account.gcs.email_address}"
}

module "state" {
  source     = "../../modules/gcp/storage"
  project_id = var.project_id
  name       = var.state_bucket
  location   = var.region
  kms_key_id = google_kms_crypto_key.state.id
  depends_on = [google_kms_crypto_key_iam_member.gcs]
}

output "state_bucket" { value = module.state.name }
