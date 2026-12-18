# GitLab project controls as code. Applied by the platform team with a group-owner token held in Vault
# (export GITLAB_TOKEN from vault kv get), never committed.
terraform {
  required_version = ">= 1.10"
  required_providers {
    gitlab = {
      source  = "gitlabhq/gitlab"
      version = "~> 18.0"
    }
  }
}

provider "gitlab" {
  base_url = var.gitlab_url
}

variable "gitlab_url" {
  type    = string
  default = "https://gitlab.com/api/v4/"
}
variable "group_id" {
  description = "Numeric id of the parent group"
  type        = number
}
variable "project_name" {
  type    = string
  default = "devsecops"
}
variable "groups" {
  description = "Group ids for approval rules (platform engineering, security, leadership, release managers)"
  type = object({
    platform   = number
    security   = number
    leadership = number
    release    = number
  })
}
