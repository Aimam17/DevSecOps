variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "private_endpoint_subnet_id" { type = string }
variable "public_network_access" {
  description = "Keep false; CI pushes from runners inside the VNet or via a dedicated scope map"
  type        = bool
  default     = false
}
variable "pull_principal_ids" {
  type    = list(string)
  default = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
