# Browser-free API checks for each public entry point, from all three clouds' regions.
# Applied together with ../terraform (symlinked module) or standalone with the same provider config.
terraform {
  required_version = ">= 1.10"
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.0"
    }
  }
}

variable "endpoints" {
  type = map(string)
  default = {
    "sample-api-aws"   = "https://sample-api.aws.example.com/readyz"
    "sample-api-azure" = "https://sample-api.azure.example.com/readyz"
    "sample-api-gcp"   = "https://sample-api.gcp.example.com/readyz"
  }
}

resource "datadog_synthetics_test" "health" {
  for_each  = var.endpoints
  name      = "${each.key} readiness"
  type      = "api"
  subtype   = "http"
  status    = "live"
  locations = ["aws:us-east-1", "azure:eastus", "gcp:us-central1"]
  message   = "${each.key} is failing readiness. @teams-platform-alerts"
  tags      = ["managed-by:terraform", "synthetics"]

  request_definition {
    method  = "GET"
    url     = each.value
    timeout = 10
  }

  assertion {
    type     = "statusCode"
    operator = "is"
    target   = "200"
  }

  assertion {
    type     = "responseTime"
    operator = "lessThan"
    target   = "1000"
  }

  assertion {
    type     = "certificate"
    operator = "isInMoreThan"
    target   = "14"
  }

  options_list {
    tick_every           = 60
    min_failure_duration = 120
    retry {
      count    = 1
      interval = 10000
    }
  }
}
