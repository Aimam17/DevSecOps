# Terraform runs: short-lived cloud credentials and the provider tokens (Datadog, GitLab, GitHub App).
path "aws/creds/terraform" { capabilities = ["read"] }
path "azure/creds/terraform" { capabilities = ["read"] }
path "gcp/roleset/terraform/token" { capabilities = ["read"] }
path "kv/data/platform/terraform/*" { capabilities = ["read"] }
# Explicitly denied: Vault's own configuration is changed only through vault/terraform by the security team.
path "sys/*" { capabilities = ["deny"] }
path "auth/token/renew-self" { capabilities = ["update"] }
