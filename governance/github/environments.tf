# Deployment environments. prod needs human reviewers (self-review blocked) and only deploys from main/tags;
# CI federates to the cloud with OIDC subjects "environment:<name>", so these gates also gate credentials.
locals {
  environments = {
    "predev" = { reviewers = false, wait = 0, branches = ["predev", "feature/*"] }
    "dev"    = { reviewers = false, wait = 0, branches = ["dev"] }
    "qa"     = { reviewers = false, wait = 0, branches = ["qa"] }
    "prod"   = { reviewers = true, wait = 10, branches = ["main", "hotfix/*"] }
    # Approval-only environments used by the pipeline decision (Dev-Lead / Leadership + Security / emergency).
    "security-approval"  = { reviewers = true, wait = 0, branches = ["*"] }
    "emergency-approval" = { reviewers = true, wait = 0, branches = ["hotfix/*"] }
  }
}

resource "github_repository_environment" "this" {
  for_each            = local.environments
  repository          = github_repository.devsecops.name
  environment         = each.key
  wait_timer          = each.value.wait
  prevent_self_review = each.value.reviewers
  can_admins_bypass   = false

  dynamic "reviewers" {
    for_each = each.value.reviewers && length(var.reviewer_team_ids) > 0 ? [1] : []
    content { teams = var.reviewer_team_ids }
  }

  deployment_branch_policy {
    protected_branches     = false
    custom_branch_policies = true
  }
}

resource "github_repository_environment_deployment_policy" "this" {
  for_each = { for pair in flatten([for env, cfg in local.environments : [for b in cfg.branches : { env = env, branch = b }]]) :
  "${pair.env}:${pair.branch}" => pair }
  repository     = github_repository.devsecops.name
  environment    = github_repository_environment.this[each.value.env].environment
  branch_pattern = each.value.branch
}
