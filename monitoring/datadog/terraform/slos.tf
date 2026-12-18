resource "datadog_service_level_objective" "pipeline_success" {
  name        = "CI pipelines succeed on protected branches"
  type        = "metric"
  description = "Share of pipelines on main/qa/dev that finish successfully"
  query {
    numerator   = "sum:ci.pipeline.count{@git.branch:(main OR qa OR dev),@ci.status:success}.as_count()"
    denominator = "sum:ci.pipeline.count{@git.branch:(main OR qa OR dev)}.as_count()"
  }
  thresholds {
    timeframe = "30d"
    target    = 95
  }
  tags = ["managed-by:terraform", "team:platform"]
}
