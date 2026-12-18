variable "region" {
  type    = string
  default = "us-east-1"
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "account_suffix" {
  description = "Makes globally unique bucket names, e.g. the account id"
  type        = string
}
variable "cluster_admin_role_arns" {
  type    = list(string)
  default = []
}
