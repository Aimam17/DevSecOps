# Release tags are immutable and only created by maintainers (or the release job running as one).
resource "gitlab_tag_protection" "releases" {
  project             = gitlab_project.devsecops.id
  tag                 = "v*"
  create_access_level = "maintainer"
}
