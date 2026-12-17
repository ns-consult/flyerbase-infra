# GitHub Actions to Google Cloud with no stored keys.
#
# GitHub's OIDC token is exchanged through a Workload Identity Federation pool for
# a short-lived token of one of two service accounts:
#   tofu-plan   any workflow run in the repo (pull requests). Read-only on the project,
#               but can read and lock state.
#   tofu-apply  only jobs bound to the protected GitHub environment (merge to main).

locals {
  repo_condition = var.github_repository_id == null ? "assertion.repository == '${var.github_repository}'" : "assertion.repository_id == '${var.github_repository_id}'"
  pool_name      = google_iam_workload_identity_pool.github.name
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = var.pool_id
  display_name              = "GitHub Actions"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-actions"
  display_name                       = "GitHub Actions OIDC"

  # Tokens from any other repo are rejected before any IAM check.
  attribute_condition = local.repo_condition

  attribute_mapping = {
    "google.subject"        = "assertion.sub"
    "attribute.repository"  = "assertion.repository"
    "attribute.environment" = "assertion.environment"
    "attribute.ref"         = "assertion.ref"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "plan" {
  project      = var.project_id
  account_id   = "tofu-plan"
  display_name = "OpenTofu plan from GitHub Actions"
}

resource "google_service_account" "apply" {
  project      = var.project_id
  account_id   = "tofu-apply"
  display_name = "OpenTofu apply from GitHub Actions"
}

resource "google_service_account_iam_member" "plan" {
  service_account_id = google_service_account.plan.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${local.pool_name}/attribute.repository/${var.github_repository}"
}

resource "google_service_account_iam_member" "apply" {
  service_account_id = google_service_account.apply.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${local.pool_name}/attribute.environment/${var.apply_environment}"
}

resource "google_project_iam_member" "plan" {
  for_each = toset(var.plan_roles)

  project = var.project_id
  role    = each.value
  member  = google_service_account.plan.member
}

resource "google_project_iam_member" "apply" {
  for_each = toset(var.apply_roles)

  project = var.project_id
  role    = each.value
  member  = google_service_account.apply.member
}

# Plan takes the state lock, so it needs to write objects too.
resource "google_storage_bucket_iam_member" "state" {
  for_each = {
    plan  = google_service_account.plan.member
    apply = google_service_account.apply.member
  }

  bucket = var.state_bucket
  role   = "roles/storage.objectUser"
  member = each.value
}

resource "google_kms_crypto_key_iam_member" "state" {
  for_each = {
    plan  = google_service_account.plan.member
    apply = google_service_account.apply.member
  }

  crypto_key_id = var.state_kms_key
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = each.value
}
