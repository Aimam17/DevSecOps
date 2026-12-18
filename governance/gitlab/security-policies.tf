# Security policy project linkage. The policy content itself lives in .gitlab/policies/security-policy.yml
# (scan execution + merge request approval policies: "Dev / Master Security Scan Policy" on the diagram).
variable "security_policy_project" {
  description = "Full path of the security policy project, e.g. platform/security-policies"
  type        = string
  default     = ""
}

data "gitlab_project" "policy" {
  count               = var.security_policy_project != "" ? 1 : 0
  path_with_namespace = var.security_policy_project
}

resource "gitlab_project_security_policy_attachment" "devsecops" {
  count          = var.security_policy_project != "" ? 1 : 0
  project        = gitlab_project.devsecops.id
  policy_project = data.gitlab_project.policy[0].id
}
