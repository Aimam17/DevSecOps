terraform {
  backend "s3" {
    bucket       = "devsecops-terraform-state"   # from terraform/bootstrap/aws
    key          = "aws/dev/platform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
