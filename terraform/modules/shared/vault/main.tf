# HashiCorp Vault on Kubernetes: HA with integrated Raft storage, TLS, cloud KMS auto-unseal, audit log
# volume, and the agent injector. Auth methods, engines and policies are configured by vault/terraform.
terraform {
  required_version = ">= 1.10"
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "~> 2.17"
    }
  }
}

variable "cloud" { type = string }
variable "chart_version" {
  type    = string
  default = "0.31.0"
}
variable "replicas" {
  type    = number
  default = 3
}
variable "seal_config" {
  description = "Seal stanza for the cloud KMS: awskms / azurekeyvault / gcpckms"
  type        = string
}
variable "tls_secret" {
  type    = string
  default = "vault-tls"
}

resource "helm_release" "vault" {
  name             = "vault"
  namespace        = "vault"
  create_namespace = true
  repository       = "https://helm.releases.hashicorp.com"
  chart            = "vault"
  version          = var.chart_version

  values = [yamlencode({
    global   = { tlsDisable = false }
    injector = { enabled = true, replicas = 2 }
    server = {
      ha = {
        enabled  = true
        replicas = var.replicas
        raft = {
          enabled   = true
          setNodeId = true
          config    = <<-HCL
            ui = true
            listener "tcp" {
              address       = "[::]:8200"
              tls_cert_file = "/vault/userconfig/${var.tls_secret}/tls.crt"
              tls_key_file  = "/vault/userconfig/${var.tls_secret}/tls.key"
            }
            storage "raft" { path = "/vault/data" }
            ${var.seal_config}
            service_registration "kubernetes" {}
          HCL
        }
      }
      auditStorage = { enabled = true, size = "20Gi" }
      volumes      = [{ name = var.tls_secret, secret = { secretName = var.tls_secret } }]
      volumeMounts = [{ name = var.tls_secret, mountPath = "/vault/userconfig/${var.tls_secret}", readOnly = true }]
      extraLabels  = { cloud = var.cloud }
    }
  })]
}
