# Dashboards are authored as JSON (../dashboards) so they can be edited in the UI, exported and diffed.
resource "datadog_dashboard_json" "this" {
  for_each  = fileset("${path.module}/../dashboards", "*.json")
  dashboard = file("${path.module}/../dashboards/${each.value}")
}
