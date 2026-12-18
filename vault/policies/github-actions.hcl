# GitHub Actions (JWT auth against token.actions.githubusercontent.com, bound to repo + environment).
path "kv/data/ci/github/{{identity.entity.aliases.AUTH_JWT_GITHUB.metadata.environment}}/*" {
  capabilities = ["read"]
}
path "kv/data/shared/notifications" {
  capabilities = ["read"]
}
path "auth/token/renew-self" { capabilities = ["update"] }
path "auth/token/lookup-self" { capabilities = ["read"] }
