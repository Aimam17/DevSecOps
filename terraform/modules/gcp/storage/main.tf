# Bucket with uniform access, public access prevention, versioning, CMEK and a retention lifecycle.
resource "google_storage_bucket" "this" {
  project                     = var.project_id
  name                        = var.name
  location                    = var.location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = false
  labels                      = var.labels

  versioning { enabled = true }

  encryption { default_kms_key_name = var.kms_key_id }

  lifecycle_rule {
    condition {
      num_newer_versions = 10
      with_state         = "ARCHIVED"
    }
    action { type = "Delete" }
  }

  dynamic "logging" {
    for_each = var.log_bucket != "" ? [1] : []
    content { log_bucket = var.log_bucket }
  }
}
