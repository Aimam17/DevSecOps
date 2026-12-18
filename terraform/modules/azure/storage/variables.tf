variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "replication" {
  type    = string
  default = "ZRS"
}
variable "public_network_access" {
  type    = bool
  default = false
}
variable "containers" {
  type    = list(string)
  default = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
variable "allowed_ip_ranges" {
  description = "Public egress IPs (e.g. CI runners) allowed through the storage firewall"
  type        = list(string)
  default     = []
}
variable "allowed_subnet_ids" {
  description = "Subnets with a Microsoft.Storage service endpoint allowed through the storage firewall"
  type        = list(string)
  default     = []
}
