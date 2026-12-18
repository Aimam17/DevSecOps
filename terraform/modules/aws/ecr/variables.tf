variable "repositories" { type = list(string) }
variable "kms_key_arn" { type = string }
variable "pull_principal_arns" {
  type    = list(string)
  default = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
