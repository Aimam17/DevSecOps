# Workloads (Kubernetes auth, bound to namespace + service account). One app sees only its own path.
path "kv/data/apps/{{identity.entity.aliases.AUTH_KUBERNETES.metadata.service_account_namespace}}/*" {
  capabilities = ["read"]
}
path "database/creds/{{identity.entity.aliases.AUTH_KUBERNETES.metadata.service_account_namespace}}" {
  capabilities = ["read"]
}
path "auth/token/renew-self" { capabilities = ["update"] }
