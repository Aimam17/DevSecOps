# GitLab CI jobs (JWT auth, bound to project + protected ref). Read-only, scoped to the pipeline's environment.
path "kv/data/ci/gitlab/{{identity.entity.aliases.AUTH_JWT_GITLAB.metadata.environment}}/*" {
  capabilities = ["read"]
}
path "kv/data/shared/notifications" {
  capabilities = ["read"]
}
path "aws/creds/ci-deployer" { capabilities = ["read"] }
path "azure/creds/ci-deployer" { capabilities = ["read"] }
path "gcp/roleset/ci-deployer/token" { capabilities = ["read"] }
path "transit/sign/release-signing" { capabilities = ["update"] }
path "auth/token/renew-self" { capabilities = ["update"] }
path "auth/token/lookup-self" { capabilities = ["read"] }
