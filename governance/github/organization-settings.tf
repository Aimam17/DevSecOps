# Organization baseline, applied only when the owner is an organization (manage_organization = true).
resource "github_organization_settings" "this" {
  count                                                        = var.manage_organization ? 1 : 0
  billing_email                                                = "platform@example.com"
  default_repository_permission                                = "read"
  members_can_create_public_repositories                       = false
  members_can_fork_private_repositories                        = false
  web_commit_signoff_required                                  = true
  advanced_security_enabled_for_new_repositories               = true
  dependabot_alerts_enabled_for_new_repositories               = true
  dependabot_security_updates_enabled_for_new_repositories     = true
  dependency_graph_enabled_for_new_repositories                = true
  secret_scanning_enabled_for_new_repositories                 = true
  secret_scanning_push_protection_enabled_for_new_repositories = true
}

resource "github_actions_organization_permissions" "this" {
  count                = var.manage_organization ? 1 : 0
  allowed_actions      = "selected"
  enabled_repositories = "all"
  allowed_actions_config {
    github_owned_allowed = true
    verified_allowed     = true
    patterns_allowed     = ["aquasecurity/*", "sigstore/*", "anchore/*", "hashicorp/*", "azure/*", "aws-actions/*", "google-github-actions/*", "gitleaks/*", "bridgecrewio/*", "returntocorp/*", "zaproxy/*"]
  }
}
