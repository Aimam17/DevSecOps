variable "location" {
  type    = string
  default = "eastus2"
}
variable "owner" { type = string }
variable "cost_center" { type = string }
variable "suffix" {
  description = "Short unique suffix for globally named resources"
  type        = string
}
variable "key_expiration" {
  type    = string
  default = "2027-12-31T00:00:00Z"
}
variable "admin_group_object_ids" {
  type    = list(string)
  default = []
}
variable "runner_ip_ranges" {
  description = "CI runner egress IPs allowed to reach Key Vault (Terraform manages keys)"
  type        = list(string)
  default     = []
}
