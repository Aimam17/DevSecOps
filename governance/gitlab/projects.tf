resource "gitlab_project" "devsecops" {
  name                                             = var.project_name
  namespace_id                                     = var.group_id
  visibility_level                                 = "private"
  default_branch                                   = "main"
  merge_method                                     = "ff"
  squash_option                                    = "default_on"
  only_allow_merge_if_pipeline_succeeds            = true
  only_allow_merge_if_all_discussions_are_resolved = true
  remove_source_branch_after_merge                 = true
  allow_merge_on_skipped_pipeline                  = false
  resolve_outdated_diff_discussions                = true
  printing_merge_request_link_enabled              = true
  ci_config_path                                   = ".gitlab-ci.yml"
  ci_forward_deployment_enabled                    = false
  shared_runners_enabled                           = false # hardened, self-hosted runners only
  restrict_user_defined_variables                  = true
  ci_pipeline_variables_minimum_override_role      = "maintainer"
}

resource "gitlab_project_level_mr_approvals" "devsecops" {
  project                                        = gitlab_project.devsecops.id
  reset_approvals_on_push                        = true
  disable_overriding_approvers_per_merge_request = true
  merge_requests_author_approval                 = false
  merge_requests_disable_committers_approval     = true
  require_reauthentication_to_approve            = true
}
