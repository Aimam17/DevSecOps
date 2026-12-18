variable "project_id" { type = string }
variable "pool_id" {
  type    = string
  default = "ci-pipelines"
}
variable "service_account_id" {
  type    = string
  default = "ci-deployer"
}
variable "github_repository" {
  type    = string
  default = ""
}
variable "gitlab_url" {
  type    = string
  default = "https://gitlab.com"
}
variable "gitlab_project_path" {
  type    = string
  default = ""
}
variable "project_roles" {
  type    = list(string)
  default = ["roles/artifactregistry.writer"]
}
