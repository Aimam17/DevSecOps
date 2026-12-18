# What every onboarded service inherits in Datadog: error-rate and latency monitors routed to Teams,
# an availability SLO and a synthetic health check.
terraform {
  required_version = ">= 1.10"
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.0"
    }
  }
}

variable "service" { type = string }
variable "environment" { type = string }
variable "health_url" { type = string }
variable "notify" {
  description = "Datadog notification handles, e.g. @teams-platform-alerts @jira-SEC"
  type        = string
  default     = "@teams-platform-alerts"
}
variable "slo_target" {
  type    = number
  default = 99.9
}
variable "p95_latency_ms" {
  type    = number
  default = 500
}

locals {
  scope = "service:${var.service},env:${var.environment}"
  tags  = ["service:${var.service}", "env:${var.environment}", "managed-by:terraform"]
}

resource "datadog_monitor" "error_rate" {
  name    = "[${var.environment}] ${var.service} error rate"
  type    = "query alert"
  query   = "sum(last_10m):sum:trace.http.request.errors{${local.scope}}.as_count() / sum:trace.http.request.hits{${local.scope}}.as_count() > 0.05"
  message = "Error rate above 5% for ${var.service} in ${var.environment}. ${var.notify}"
  monitor_thresholds {
    critical = 0.05
    warning  = 0.02
  }
  notify_no_data = false
  tags           = local.tags
}

resource "datadog_monitor" "latency" {
  name    = "[${var.environment}] ${var.service} p95 latency"
  type    = "query alert"
  query   = "percentile(last_10m):p95:trace.http.request{${local.scope}} > ${var.p95_latency_ms / 1000}"
  message = "p95 latency above ${var.p95_latency_ms} ms for ${var.service}. ${var.notify}"
  monitor_thresholds {
    critical = var.p95_latency_ms / 1000
  }
  tags = local.tags
}

resource "datadog_service_level_objective" "availability" {
  name        = "${var.service} availability (${var.environment})"
  type        = "metric"
  description = "Share of requests that are not server errors"
  query {
    numerator   = "sum:trace.http.request.hits{${local.scope}}.as_count() - sum:trace.http.request.errors{${local.scope}}.as_count()"
    denominator = "sum:trace.http.request.hits{${local.scope}}.as_count()"
  }
  thresholds {
    timeframe = "30d"
    target    = var.slo_target
  }
  tags = local.tags
}

resource "datadog_synthetics_test" "health" {
  name      = "${var.service} health (${var.environment})"
  type      = "api"
  subtype   = "http"
  status    = "live"
  locations = ["aws:us-east-1", "azure:eastus", "gcp:us-central1"]
  message   = "${var.service} health check failing in ${var.environment}. ${var.notify}"
  tags      = local.tags

  request_definition {
    method = "GET"
    url    = var.health_url
  }

  assertion {
    type     = "statusCode"
    operator = "is"
    target   = "200"
  }

  options_list {
    tick_every = 300
    retry {
      count    = 2
      interval = 30000
    }
  }
}

output "slo_id" { value = datadog_service_level_objective.availability.id }
