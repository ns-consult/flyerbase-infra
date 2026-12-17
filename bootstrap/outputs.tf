output "state_bucket" {
  value = google_storage_bucket.state.name
}

output "state_kms_key" {
  description = "Full key id for the gcp_kms key provider."
  value       = google_kms_crypto_key.tofu_state.id
}

output "github_variables" {
  description = "Repository and environment variables for .github/workflows/tofu.yml."
  value = {
    GCP_PROJECT_ID                 = var.project_id
    GCP_REGION                     = var.region
    GCP_STATE_BUCKET               = google_storage_bucket.state.name
    GCP_STATE_KMS_KEY              = google_kms_crypto_key.tofu_state.id
    GCP_WORKLOAD_IDENTITY_PROVIDER = module.github_oidc.workload_identity_provider
    GCP_PLAN_SERVICE_ACCOUNT       = module.github_oidc.plan_service_account
    GCP_APPLY_SERVICE_ACCOUNT      = module.github_oidc.apply_service_account
  }
}
