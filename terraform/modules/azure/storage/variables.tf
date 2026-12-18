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
