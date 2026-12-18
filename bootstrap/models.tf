# Live model evaluations from GitHub Actions.
#
# The flyerbase repo's agent tests run against the real model (Gemini on
# Vertex AI) when they can get credentials. A third provider in the GitHub
# pool lets that repo's workflows, on any branch, act as the model-eval
# service account, which can call Vertex AI models and nothing else. Pull
# requests from forks get no OIDC token, so they never reach it. No keys.

resource "google_iam_workload_identity_pool_provider" "model_eval" {
  project                            = var.project_id
  workload_identity_pool_id          = module.github_oidc.pool_id
  workload_identity_pool_provider_id = "flyerbase-model-eval"
  display_name                       = "flyerbase live model evals"

  attribute_condition = local.image_repo_condition

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
    "attribute.ref"        = "assertion.ref"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "model_eval" {
  project      = var.project_id
  account_id   = "model-eval"
  display_name = "Runs flyerbase agent evals against Vertex AI from GitHub Actions"
}

resource "google_service_account_iam_member" "model_eval" {
  service_account_id = google_service_account.model_eval.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${module.github_oidc.pool_name}/attribute.repository/${var.image_repository}"
}

resource "google_project_iam_member" "model_eval" {
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = google_service_account.model_eval.member

  depends_on = [google_project_service.this]
}
