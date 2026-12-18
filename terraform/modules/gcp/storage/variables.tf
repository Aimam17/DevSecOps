variable "project_id" { type = string }
variable "name" { type = string }
variable "location" { type = string }
variable "kms_key_id" { type = string }
variable "log_bucket" {
  type    = string
  default = ""
}
variable "labels" {
  type    = map(string)
  default = {}
}
