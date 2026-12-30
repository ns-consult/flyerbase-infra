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

output "image_github_variables" {
  description = "Repository Actions variables for the flyerbase repo's image workflows."
  value = {
    GCP_PROJECT_ID                 = var.project_id
    GCP_REGION                     = var.region
    GCP_IMAGE_REPOSITORY           = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images.repository_id}"
    GCP_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.images.name
    GCP_IMAGE_SERVICE_ACCOUNT      = google_service_account.image_push.email
  }
}

output "model_eval_github_variables" {
  description = "Repository Actions variables for the flyerbase repo's live model eval workflow."
  value = {
    GCP_PROJECT_ID                 = var.project_id
    GCP_MODEL_EVAL_PROVIDER        = google_iam_workload_identity_pool_provider.model_eval.name
    GCP_MODEL_EVAL_SERVICE_ACCOUNT = google_service_account.model_eval.email
  }
}

output "hosted_image_github_variables" {
  description = "Repository Actions variables for the flyerbase-cloud repo's image workflow."
  value = {
    GCP_REGION                     = var.region
    GCP_IMAGE_REPOSITORY           = "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.hosted.repository_id}"
    GCP_WORKLOAD_IDENTITY_PROVIDER = google_iam_workload_identity_pool_provider.hosted_images.name
    GCP_IMAGE_SERVICE_ACCOUNT      = google_service_account.hosted_image_push.email
  }
}
