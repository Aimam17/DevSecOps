# Vault configuration as code. Applied by the security team (VAULT_ADDR + an admin token issued through
# an approved break-glass or OIDC login, never a root token).
terraform {
  required_version = ">= 1.10"
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
  }
}

provider "vault" {}

variable "github_repository" {
  type    = string
  default = "Aimam17/DevSecOps"
}
variable "gitlab_url" {
  type    = string
  default = "https://gitlab.com"
}
variable "gitlab_project_path" {
  type    = string
  default = "platform/devsecops"
}
variable "kubernetes_host" {
  type    = string
  default = "https://kubernetes.default.svc"
}
variable "environments" {
  type    = list(string)
  default = ["dev", "qa", "prod"]
}
