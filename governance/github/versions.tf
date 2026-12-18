# GitHub repository/org controls as code. Run with a GitHub App installation token sourced from Vault.
terraform {
  required_version = ">= 1.10"
  required_providers {
    github = {
      source  = "integrations/github"
      version = "~> 6.0"
    }
  }
}

provider "github" {
  owner = var.owner
}

variable "owner" {
  type    = string
  default = "Aimam17"
}
variable "repository" {
  type    = string
  default = "DevSecOps"
}
variable "manage_organization" {
  description = "Only true when owner is an organization (organization-settings.tf)"
  type        = bool
  default     = false
}
variable "reviewer_team_ids" {
  description = "Team ids allowed as environment reviewers (prod requires leadership/security)"
  type        = list(number)
  default     = []
}
