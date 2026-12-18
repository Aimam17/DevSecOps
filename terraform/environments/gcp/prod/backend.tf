terraform {
  backend "gcs" {
    bucket = "devsecops-terraform-state"   # from terraform/bootstrap/gcp
    prefix = "gcp/prod/platform"
  }
}
