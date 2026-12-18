# Approval matrix (governance/policies/approval-matrix.yaml) as GitLab approval rules.
resource "gitlab_project_approval_rule" "platform" {
  project            = gitlab_project.devsecops.id
  name               = "platform-engineering"
  approvals_required = 1
  group_ids          = [var.groups.platform]
}

resource "gitlab_project_approval_rule" "qa_promotion" {
  project              = gitlab_project.devsecops.id
  name                 = "qa-promotion"
  approvals_required   = 1
  group_ids            = [var.groups.platform]
  protected_branch_ids = [gitlab_branch_protection.this["qa"].branch_protection_id]
}

resource "gitlab_project_approval_rule" "production_release" {
  project              = gitlab_project.devsecops.id
  name                 = "production-release"
  approvals_required   = 2
  group_ids            = [var.groups.release, var.groups.leadership]
  protected_branch_ids = [gitlab_branch_protection.this["main"].branch_protection_id]
}

# "Leadership + Security approvals" on the diagram: only required when the scan policy finds new criticals
# (rule_type any_approver is narrowed by the scan result policy in security-policies.tf).
resource "gitlab_project_approval_rule" "security" {
  project              = gitlab_project.devsecops.id
  name                 = "security-review"
  approvals_required   = 1
  group_ids            = [var.groups.security]
  protected_branch_ids = [gitlab_branch_protection.this["main"].branch_protection_id]
}
