# Platform-wide monitors: pipeline health, cluster health, security signals, drift, Vault.
locals {
  tags = ["managed-by:terraform", "team:platform"]
}

resource "datadog_monitor" "pipeline_failure_rate" {
  name    = "CI pipeline failure rate high"
  type    = "ci-pipelines alert"
  query   = "ci-pipelines(\"ci_level:pipeline @git.branch:(main OR qa OR dev) @ci.status:error\").rollup(\"count\").by(\"@ci.pipeline.name\").last(\"1h\") > 3"
  message = "More than 3 failed pipelines in the last hour on protected branches. ${var.teams_handle}"
  tags    = local.tags
}

resource "datadog_monitor" "deployment_failed" {
  name    = "Deployment / release failed"
  type    = "event-v2 alert"
  query   = "events(\"source:argocd OR source:github status:error tags:(release OR deployment)\").rollup(\"count\").last(\"5m\") > 0"
  message = "A release or deployment failed. Rollback runbook: docs/runbooks/rollback.md ${var.teams_handle}"
  tags    = local.tags
}

resource "datadog_monitor" "pod_crashloop" {
  name    = "Pods in CrashLoopBackOff"
  type    = "query alert"
  query   = "max(last_10m):max:kubernetes_state.container.status_report.count.waiting{reason:crashloopbackoff} by {kube_cluster_name,kube_namespace} > 0"
  message = "Pods crash-looping in {{kube_namespace.name}} on {{kube_cluster_name.name}}. ${var.teams_handle}"
  monitor_thresholds { critical = 0 }
  tags = local.tags
}

resource "datadog_monitor" "node_not_ready" {
  name    = "Kubernetes node not ready"
  type    = "service check"
  query   = "\"kubernetes_state.node.ready\".over(\"*\").by(\"kube_cluster_name\",\"node\").last(3).count_by_status()"
  message = "Node {{node.name}} not ready. ${var.teams_handle}"
  monitor_thresholds {
    critical = 2
    warning  = 1
    ok       = 1
  }
  tags = local.tags
}

resource "datadog_monitor" "falco_critical" {
  name    = "Runtime security: critical Falco event"
  type    = "log alert"
  query   = "logs(\"source:falco priority:(Critical OR Emergency OR Alert)\").index(\"*\").rollup(\"count\").last(\"5m\") > 0"
  message = "Critical runtime security event. Follow docs/runbooks/secret-leak.md if credentials are involved. ${var.teams_handle} @jira-SEC"
  tags    = concat(local.tags, ["security"])
}

resource "datadog_monitor" "kyverno_violations" {
  name    = "Admission policy violations (Kyverno)"
  type    = "query alert"
  query   = "sum(last_15m):sum:kyverno.policy.results.count{policy_result:fail,policy_validation_mode:enforce}.as_count() > 5"
  message = "Repeated admission denials; something is trying to deploy unsigned or non-compliant workloads. ${var.teams_handle}"
  monitor_thresholds { critical = 5 }
  tags = concat(local.tags, ["security"])
}

resource "datadog_monitor" "vault_sealed" {
  name    = "Vault sealed or unreachable"
  type    = "service check"
  query   = "\"vault.can_connect\".over(\"*\").by(\"vault_cluster\").last(2).count_by_status()"
  message = "Vault is unreachable or sealed. Runbook: docs/runbooks/vault-outage.md ${var.teams_handle}"
  monitor_thresholds {
    critical = 1
    ok       = 1
  }
  tags = local.tags
}

resource "datadog_monitor" "terraform_drift" {
  name    = "Terraform drift detected"
  type    = "event-v2 alert"
  query   = "events(\"source:terraform tags:drift-detected\").rollup(\"count\").last(\"1d\") > 0"
  message = "Scheduled plan found drift from code. ${var.teams_handle}"
  tags    = local.tags
}

module "service" {
  source      = "../../../terraform/modules/shared/datadog"
  for_each    = var.services
  service     = each.key
  environment = "prod"
  health_url  = each.value.health_url
  notify      = var.teams_handle
}
