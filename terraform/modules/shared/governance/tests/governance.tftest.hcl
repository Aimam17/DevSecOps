# terraform test (runs offline: the module has no providers).
variables {
  project     = "devsecops"
  environment = "prod"
  cloud       = "gcp"
  owner       = "Platform Team"
  cost_center = "CC-1001"
}

run "tags_are_complete" {
  command = plan
  assert {
    condition     = output.tags["managed-by"] == "terraform" && output.tags["environment"] == "prod"
    error_message = "mandatory tags missing"
  }
  assert {
    condition     = output.prefix == "devsecops-prod"
    error_message = "naming prefix wrong"
  }
}

run "gcp_labels_are_valid" {
  command = plan
  assert {
    condition     = alltrue([for k, v in output.labels : can(regex("^[a-z0-9_-]{0,63}$", v)) && can(regex("^[a-z][a-z0-9_-]*$", k))])
    error_message = "labels must be lowercase [a-z0-9_-]"
  }
  assert {
    condition     = output.labels["owner"] == "platform_team"
    error_message = "label sanitising failed"
  }
}

run "rejects_unknown_environment" {
  command = plan
  variables {
    environment = "staging"
  }
  expect_failures = [var.environment]
}
