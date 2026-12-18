variable "role_name" { type = string }
variable "github_repository" {
  description = "owner/repo allowed to assume the role ('' to disable)"
  type        = string
  default     = ""
}
variable "allowed_subjects" {
  description = "GitHub OIDC subject suffixes, e.g. environment:prod or ref:refs/heads/main"
  type        = list(string)
  default     = ["ref:refs/heads/main"]
}
variable "gitlab_url" {
  type    = string
  default = "https://gitlab.com"
}
variable "gitlab_project_path" {
  type    = string
  default = ""
}
variable "gitlab_protected_refs" {
  type    = list(string)
  default = ["main"]
}
variable "policy_arns" {
  type    = list(string)
  default = []
}
variable "tags" {
  type    = map(string)
  default = {}
}
