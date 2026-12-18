variable "name" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "kubernetes_version" {
  type    = string
  default = null # latest stable when null
}
variable "subnet_id" { type = string }
variable "sku_tier" {
  type    = string
  default = "Standard"
}
variable "system_vm_size" {
  type    = string
  default = "Standard_D4ds_v5"
}
variable "app_vm_size" {
  type    = string
  default = "Standard_D4ds_v5"
}
variable "min_nodes" {
  type    = number
  default = 2
}
variable "max_nodes" {
  type    = number
  default = 6
}
variable "admin_group_object_ids" {
  type    = list(string)
  default = []
}
variable "kms_key_id" { type = string }
variable "log_analytics_workspace_id" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
