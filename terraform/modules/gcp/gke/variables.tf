variable "project_id" { type = string }
variable "name" { type = string }
variable "region" { type = string }
variable "network_id" { type = string }
variable "subnetwork_id" { type = string }
variable "master_cidr" {
  type    = string
  default = "172.16.0.0/28"
}
variable "private_endpoint" {
  type    = bool
  default = true
}
variable "authorized_cidrs" {
  type    = list(string)
  default = []
}
variable "kms_key_id" { type = string }
variable "machine_type" {
  type    = string
  default = "e2-standard-4"
}
variable "spot" {
  type    = bool
  default = false
}
variable "min_nodes" {
  type    = number
  default = 1
}
variable "max_nodes" {
  type    = number
  default = 4
}
variable "deletion_protection" {
  type    = bool
  default = true
}
variable "labels" {
  type    = map(string)
  default = {}
}
