variable "name" { type = string }
variable "kubernetes_version" {
  type    = string
  default = "1.34"
}
variable "private_subnet_ids" { type = list(string) }
variable "public_endpoint_cidrs" {
  description = "Empty = private API endpoint only (reach it from the VPC / VPN)"
  type        = list(string)
  default     = []
}
variable "kms_key_arn" { type = string }
variable "instance_types" {
  type    = list(string)
  default = ["m7i.large"]
}
variable "spot" {
  type    = bool
  default = false
}
variable "min_nodes" {
  type    = number
  default = 2
}
variable "max_nodes" {
  type    = number
  default = 6
}
variable "admin_role_arns" {
  description = "IAM roles (SSO permission sets) granted cluster admin through access entries"
  type        = list(string)
  default     = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
