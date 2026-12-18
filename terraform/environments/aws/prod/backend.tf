terraform {
  backend "s3" {
    bucket       = "devsecops-terraform-state"   # from terraform/bootstrap/aws
    key          = "aws/prod/platform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
