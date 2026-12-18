variable "name" { type = string }
variable "description" {
  type    = string
  default = "devsecops framework key"
}
variable "service_principals" {
  type    = list(string)
  default = ["logs.amazonaws.com", "s3.amazonaws.com"]
}
variable "tags" {
  type    = map(string)
  default = {}
}
