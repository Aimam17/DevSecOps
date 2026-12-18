# Public on purpose: this is an open reference framework. Suppression is reviewed via CODEOWNERS (/governance/).
#trivy:ignore:AVD-GIT-0001
resource "github_repository" "devsecops" {
  # checkov:skip=CKV_GIT_1: public by design (open reference framework)
  name                        = var.repository
  description                 = "Enterprise multicloud DevSecOps framework: governed pipelines, IaC, policy as code"
  visibility                  = "public"
  has_issues                  = true
  has_wiki                    = false
  allow_merge_commit          = false
  allow_squash_merge          = true
  allow_rebase_merge          = true
  allow_auto_merge            = false
  delete_branch_on_merge      = true
  web_commit_signoff_required = true
  vulnerability_alerts        = true

  security_and_analysis {
    secret_scanning { status = "enabled" }
    secret_scanning_push_protection { status = "enabled" }
  }

  lifecycle { prevent_destroy = true }
}

resource "github_repository_dependabot_security_updates" "devsecops" {
  repository = github_repository.devsecops.id
  enabled    = true
}
