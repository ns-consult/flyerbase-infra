output "workload_identity_provider" {
  description = "Set as the GitHub variable GCP_WORKLOAD_IDENTITY_PROVIDER."
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "plan_service_account" {
  description = "Set as the GitHub variable GCP_PLAN_SERVICE_ACCOUNT."
  value       = google_service_account.plan.email
}

output "apply_service_account" {
  description = "Set as the GitHub variable GCP_APPLY_SERVICE_ACCOUNT on the apply environment."
  value       = google_service_account.apply.email
}
