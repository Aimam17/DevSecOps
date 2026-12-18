# Branch model from the pipeline diagram: predev -> dev -> qa -> main (master), with hotfix/* cut from main.
locals {
  protected = {
    main   = { push = "no one", merge = "maintainer", code_owner = true }
    qa     = { push = "no one", merge = "maintainer", code_owner = true }
    dev    = { push = "no one", merge = "developer", code_owner = false }
    predev = { push = "no one", merge = "developer", code_owner = false }
  }
}

resource "gitlab_branch_protection" "this" {
  for_each                     = local.protected
  project                      = gitlab_project.devsecops.id
  branch                       = each.key
  push_access_level            = each.value.push
  merge_access_level           = each.value.merge
  unprotect_access_level       = "maintainer"
  allow_force_push             = false
  code_owner_approval_required = each.value.code_owner
}

resource "gitlab_branch_protection" "hotfix" {
  project                      = gitlab_project.devsecops.id
  branch                       = "hotfix/*"
  push_access_level            = "developer"
  merge_access_level           = "maintainer"
  allow_force_push             = false
  code_owner_approval_required = true
}
