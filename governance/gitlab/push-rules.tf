# Mirrors governance/policies/branch-naming.yaml and commit-policy.yaml (enforced server-side here and
# in CI by `python -m pipeline_kit check-branch / check-commits`).
resource "gitlab_project_push_rules" "devsecops" {
  project                       = gitlab_project.devsecops.id
  commit_message_regex          = "^(feat|fix|sec|perf|refactor|docs|test|build|ci|chore|revert)(\\([a-z0-9-]+\\))?!?: .+"
  branch_name_regex             = "^(main|master|qa|dev|predev|(feature|bugfix|security|hotfix)/[A-Z][A-Z0-9]+-[0-9]+-[a-z0-9-]+|release/v[0-9]+\\.[0-9]+\\.[0-9]+|renovate/.+|dependabot/.+)$"
  prevent_secrets               = true
  deny_delete_tag               = true
  member_check                  = true
  reject_unsigned_commits       = true
  commit_committer_check        = true
  commit_committer_name_check   = true
  max_file_size                 = 10
  file_name_regex               = "(\\.pem|\\.key|\\.p12|\\.pfx|id_rsa|\\.tfstate|\\.env)$"
}
