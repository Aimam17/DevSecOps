# Same branch model as GitLab: main protected hardest, then qa, dev, predev.
locals {
  # Job names of .github/workflows/ci.yml (status check contexts).
  required_checks = ["tests", "kubernetes", "terraform", "ansible", "actionlint", "gate-blocks-known-bad-build", "promotion"]
}

resource "github_repository_ruleset" "main" {
  name        = "main"
  repository  = github_repository.devsecops.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~DEFAULT_BRANCH", "refs/heads/master"]
      exclude = []
    }
  }

  rules {
    deletion                = true
    non_fast_forward        = true
    required_linear_history = true
    required_signatures     = true

    pull_request {
      required_approving_review_count   = 2
      dismiss_stale_reviews_on_push     = true
      require_code_owner_review         = true
      require_last_push_approval        = true
      required_review_thread_resolution = true
    }

    required_status_checks {
      strict_required_status_checks_policy = true
      dynamic "required_check" {
        for_each = local.required_checks
        content { context = required_check.value }
      }
    }

    commit_message_pattern {
      name     = "conventional commits"
      operator = "regex"
      pattern  = "^(feat|fix|sec|perf|refactor|docs|test|build|ci|chore|revert)(\\([a-z0-9-]+\\))?!?: .+"
    }
  }
}

resource "github_repository_ruleset" "promotion_branches" {
  name        = "promotion-branches"
  repository  = github_repository.devsecops.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/heads/qa", "refs/heads/dev", "refs/heads/predev"]
      exclude = []
    }
  }

  rules {
    deletion         = true
    non_fast_forward = true
    pull_request {
      required_approving_review_count = 1
      dismiss_stale_reviews_on_push   = true
      require_last_push_approval      = true
    }
    required_status_checks {
      dynamic "required_check" {
        for_each = local.required_checks
        content { context = required_check.value }
      }
    }
  }
}

resource "github_repository_ruleset" "branch_names" {
  name        = "branch-naming"
  repository  = github_repository.devsecops.name
  target      = "branch"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["~ALL"]
      exclude = ["refs/heads/main", "refs/heads/master", "refs/heads/qa", "refs/heads/dev", "refs/heads/predev",
      "refs/heads/renovate/**", "refs/heads/dependabot/**"]
    }
  }

  rules {
    branch_name_pattern {
      name     = "type/JIRA-123-description"
      operator = "regex"
      pattern  = "^(feature|bugfix|security|hotfix)/[A-Z][A-Z0-9]+-[0-9]+-[a-z0-9-]+$|^release/v[0-9]+\\.[0-9]+\\.[0-9]+$"
    }
  }
}

resource "github_repository_ruleset" "release_tags" {
  name        = "release-tags"
  repository  = github_repository.devsecops.name
  target      = "tag"
  enforcement = "active"

  conditions {
    ref_name {
      include = ["refs/tags/v*"]
      exclude = []
    }
  }

  rules {
    deletion         = true
    update           = true
    non_fast_forward = true
  }
}
