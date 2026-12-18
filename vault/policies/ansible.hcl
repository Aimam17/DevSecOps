# Ansible: signed SSH certificates instead of shared keys, plus agent API keys.
path "ssh-client-signer/sign/ansible" { capabilities = ["create", "update"] }
path "kv/data/platform/ansible/*" { capabilities = ["read"] }
path "kv/data/platform/datadog" { capabilities = ["read"] }
path "auth/token/renew-self" { capabilities = ["update"] }
