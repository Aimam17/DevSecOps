locals {
  policy_files = ["gitlab-ci", "github-actions", "terraform", "ansible", "kubernetes"]
}

resource "vault_policy" "this" {
  for_each = toset(local.policy_files)
  name     = each.value
  policy   = file("${path.module}/../policies/${each.value}.hcl")
}
