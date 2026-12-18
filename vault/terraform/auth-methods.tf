resource "vault_jwt_auth_backend" "github" {
  path               = "jwt-github"
  oidc_discovery_url = "https://token.actions.githubusercontent.com"
  bound_issuer       = "https://token.actions.githubusercontent.com"
  description        = "GitHub Actions OIDC"
}

resource "vault_jwt_auth_backend" "gitlab" {
  path               = "jwt-gitlab"
  oidc_discovery_url = var.gitlab_url
  bound_issuer       = var.gitlab_url
  description        = "GitLab CI id_tokens"
}

resource "vault_auth_backend" "kubernetes" {
  type        = "kubernetes"
  description = "In-cluster workloads"
}

resource "vault_kubernetes_auth_backend_config" "this" {
  backend         = vault_auth_backend.kubernetes.path
  kubernetes_host = var.kubernetes_host
}

resource "vault_auth_backend" "approle_breakglass" {
  type        = "approle"
  path        = "approle-breakglass"
  description = "Emergency access only; secret ids are response-wrapped and audited (docs/runbooks/emergency-access.md)"
  tune {
    max_lease_ttl     = "1h"
    default_lease_ttl = "15m"
  }
}
