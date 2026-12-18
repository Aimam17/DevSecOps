# Datadog configuration as code. DD_API_KEY / DD_APP_KEY come from Vault (kv/platform/datadog) at run time.
terraform {
  required_version = ">= 1.10"
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.0"
    }
  }
}

provider "datadog" {
  api_url = var.datadog_api_url
}

variable "datadog_api_url" {
  type    = string
  default = "https://api.datadoghq.com/"
}
variable "teams_handle" {
  description = "Datadog Microsoft Teams integration handle"
  type        = string
  default     = "@teams-platform-alerts"
}
variable "services" {
  type = map(object({ health_url = string }))
  default = {
    sample-api = { health_url = "https://sample-api.example.com/healthz" }
  }
}
