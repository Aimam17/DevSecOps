resource "vault_mount" "kv" {
  path        = "kv"
  type        = "kv"
  options     = { version = "2" }
  description = "Static secrets (versioned)"
}

resource "vault_kv_secret_backend_v2" "kv" {
  mount                = vault_mount.kv.path
  max_versions         = 10
  delete_version_after = 0
  cas_required         = true
}

resource "vault_mount" "transit" {
  path        = "transit"
  type        = "transit"
  description = "Signing and encryption as a service"
}

resource "vault_transit_secret_backend_key" "release_signing" {
  backend            = vault_mount.transit.path
  name               = "release-signing"
  type               = "ecdsa-p256"
  deletion_allowed   = false
  exportable         = false
  auto_rotate_period = 7776000
}

resource "vault_mount" "ssh" {
  path        = "ssh-client-signer"
  type        = "ssh"
  description = "Short-lived SSH certificates for Ansible and operators"
}

resource "vault_ssh_secret_backend_ca" "this" {
  backend              = vault_mount.ssh.path
  generate_signing_key = true
}

resource "vault_ssh_secret_backend_role" "ansible" {
  backend                 = vault_mount.ssh.path
  name                    = "ansible"
  key_type                = "ca"
  allow_user_certificates = true
  allowed_users           = "ansible"
  default_user            = "ansible"
  ttl                     = "1800"
  max_ttl                 = "3600"
  default_extensions      = { "permit-pty" = "" }
}

resource "vault_audit" "file" {
  type = "file"
  options = {
    file_path = "/vault/audit/audit.log"
    log_raw   = "false"
  }
}
