# What the functions of hosted apps print stays out of Cloud Logging.
#
# Their owners write that code, and a loop that prints without end would be a bill
# without end. The owners read the lines from the cluster, through the
# Environment controller (flyerbase docs/projects.md, "Logs of an app's functions").
#
# It is here and not in envs/, so that CI needs no right to change where the
# project's logs go.
resource "google_logging_project_exclusion" "app_functions" {
  project     = var.project_id
  name        = "flyerbase-app-functions"
  description = "Output of hosted apps' own functions; it would be billed"

  # Names that only the Environment controller gives.
  filter = <<-EOT
    resource.type="k8s_container"
    resource.labels.container_name="functions"
    resource.labels.pod_name=~"^flyerbase-app-functions-"
  EOT

  depends_on = [google_project_service.this]
}
