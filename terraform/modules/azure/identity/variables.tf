variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "federated_subjects" {
  description = "name => { issuer, subject }, e.g. AKS: system:serviceaccount:ns:sa; GitHub: repo:owner/repo:environment:prod"
  type = map(object({
    issuer  = string
    subject = string
  }))
  default = {}
}
variable "role_assignments" {
  type = list(object({
    role  = string
    scope = string
  }))
  default = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
