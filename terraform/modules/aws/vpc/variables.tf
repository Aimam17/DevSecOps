variable "name" { type = string }
variable "cidr" { type = string }
variable "az_count" {
  type    = number
  default = 3
}
variable "single_nat_gateway" {
  description = "One NAT for dev/qa to save cost; one per AZ in prod"
  type        = bool
  default     = true
}
variable "kms_key_arn" { type = string }
variable "tags" {
  type    = map(string)
  default = {}
}
