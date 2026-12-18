variable "name" { type = string }
variable "kms_key_arn" { type = string }
variable "access_log_bucket" {
  type    = string
  default = ""
}
variable "noncurrent_days" {
  type    = number
  default = 90
}
variable "tags" {
  type    = map(string)
  default = {}
}
