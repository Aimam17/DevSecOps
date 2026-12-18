variable "project_id" { type = string }
variable "location" { type = string }
variable "name" { type = string }
variable "kms_key_id" { type = string }
variable "reader_members" {
  type    = list(string)
  default = []
}
variable "labels" {
  type    = map(string)
  default = {}
}
