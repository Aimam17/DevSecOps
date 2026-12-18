# Short-lived CI identity: GitHub Actions and GitLab CI exchange their OIDC tokens for scoped roles.
# Trust is pinned to this repository and to protected branches/environments - no static access keys.
resource "aws_iam_openid_connect_provider" "github" {
  count          = var.github_repository != "" ? 1 : 0
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
  tags           = var.tags
}

resource "aws_iam_openid_connect_provider" "gitlab" {
  count          = var.gitlab_project_path != "" ? 1 : 0
  url            = var.gitlab_url
  client_id_list = [var.gitlab_url]
  tags           = var.tags
}

data "aws_iam_policy_document" "ci_trust" {
  dynamic "statement" {
    for_each = var.github_repository != "" ? [1] : []
    content {
      actions = ["sts:AssumeRoleWithWebIdentity"]
      principals {
        type        = "Federated"
        identifiers = [aws_iam_openid_connect_provider.github[0].arn]
      }
      condition {
        test     = "StringEquals"
        variable = "token.actions.githubusercontent.com:aud"
        values   = ["sts.amazonaws.com"]
      }
      condition {
        test     = "StringLike"
        variable = "token.actions.githubusercontent.com:sub"
        values   = [for s in var.allowed_subjects : "repo:${var.github_repository}:${s}"]
      }
    }
  }
  dynamic "statement" {
    for_each = var.gitlab_project_path != "" ? [1] : []
    content {
      actions = ["sts:AssumeRoleWithWebIdentity"]
      principals {
        type        = "Federated"
        identifiers = [aws_iam_openid_connect_provider.gitlab[0].arn]
      }
      condition {
        test     = "StringLike"
        variable = "${trimprefix(var.gitlab_url, "https://")}:sub"
        values   = [for b in var.gitlab_protected_refs : "project_path:${var.gitlab_project_path}:ref_type:branch:ref:${b}"]
      }
    }
  }
}

resource "aws_iam_role" "ci" {
  name                 = var.role_name
  assume_role_policy   = data.aws_iam_policy_document.ci_trust.json
  max_session_duration = 3600
  tags                 = var.tags
}

resource "aws_iam_role_policy_attachment" "ci" {
  for_each   = toset(var.policy_arns)
  role       = aws_iam_role.ci.name
  policy_arn = each.value
}
