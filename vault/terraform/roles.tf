# GitHub: one role per deployment environment, bound to this repo and the GitHub environment claim, so a
# job only gets prod secrets after the prod environment's required reviewers approved it.
resource "vault_jwt_auth_backend_role" "github" {
  for_each        = toset(var.environments)
  backend         = vault_jwt_auth_backend.github.path
  role_name       = "github-${each.value}"
  role_type       = "jwt"
  user_claim      = "sub"
  bound_audiences = ["https://github.com/${split("/", var.github_repository)[0]}"]
  bound_claims = {
    repository  = var.github_repository
    environment = each.value
  }
  claim_mappings = { environment = "environment" }
  token_policies = [vault_policy.this["github-actions"].name]
  token_ttl      = 900
  token_max_ttl  = 1800
}

# GitLab: protected refs only; prod additionally requires the main branch.
resource "vault_jwt_auth_backend_role" "gitlab" {
  for_each        = toset(var.environments)
  backend         = vault_jwt_auth_backend.gitlab.path
  role_name       = "gitlab-${each.value}"
  role_type       = "jwt"
  user_claim      = "user_email"
  bound_audiences = ["https://vault.example.com"]
  bound_claims = merge(
    { project_path = var.gitlab_project_path, ref_protected = "true", environment = each.value },
    each.value == "prod" ? { ref = "main", ref_type = "branch" } : {}
  )
  claim_mappings = { environment = "environment" }
  token_policies = [vault_policy.this["gitlab-ci"].name]
  token_ttl      = 900
  token_max_ttl  = 1800
}

resource "vault_kubernetes_auth_backend_role" "sample_api" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "sample-api"
  bound_service_account_names      = ["sample-api"]
  bound_service_account_namespaces = ["sample-api"]
  token_policies                   = [vault_policy.this["kubernetes"].name]
  token_ttl                        = 3600
  audience                         = "vault"
}

resource "vault_kubernetes_auth_backend_role" "ansible_runner" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "ansible"
  bound_service_account_names      = ["ansible-runner"]
  bound_service_account_namespaces = ["platform-automation"]
  token_policies                   = [vault_policy.this["ansible"].name]
  token_ttl                        = 1800
}

resource "vault_policy" "snapshot" {
  name   = "raft-snapshot"
  policy = <<-HCL
    path "sys/storage/raft/snapshot" {
      capabilities = ["read"]
    }
  HCL
}

resource "vault_kubernetes_auth_backend_role" "snapshot" {
  backend                          = vault_auth_backend.kubernetes.path
  role_name                        = "snapshot"
  bound_service_account_names      = ["vault-snapshot"]
  bound_service_account_namespaces = ["vault"]
  token_policies                   = [vault_policy.snapshot.name]
  token_ttl                        = 600
}
