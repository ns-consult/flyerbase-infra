# bootstrap

One-time setup for a Google Cloud project. Run it once, by hand, as a project
Owner. Everything after this runs from CI with no stored keys.

It creates:

- the APIs the other roots need
- `PROJECT-tofu-state`, a versioned GCS bucket for state; the `gcs` backend locks natively
- Cloud KMS key `tofu-state` (90-day rotation) for OpenTofu state encryption
- a Workload Identity Federation pool for GitHub Actions, and two service accounts:
  `tofu-plan` (read-only, any workflow in this repo) and `tofu-apply` (only jobs in the
  protected `dev` GitHub environment)
- A rule that keeps the output of hosted apps' functions out of Cloud Logging
- Artifact Registry repository `flyerbase` (Docker) and an `image-push` service account
  that only the flyerbase repo's `main` branch workflows can use, through a second
  provider in the same pool
- The same again for the hosted Flyerbase's dashboard: a repository `flyerbase-cloud` and
  `hosted-image-push`, for the flyerbase-cloud repo only

## Steps

```sh
gcloud auth application-default login
cat > bootstrap/terraform.tfvars <<VARS
project_id           = "YOUR-PROJECT"
region               = "us-central1"
github_repository_id = "$(gh api repos/ns-consult/flyerbase-infra --jq .id)"
VARS
tofu -chdir=bootstrap init
tofu -chdir=bootstrap apply
tofu -chdir=bootstrap output github_variables
tofu -chdir=bootstrap output image_github_variables
tofu -chdir=bootstrap output model_eval_github_variables
tofu -chdir=bootstrap output hosted_image_github_variables
```

Then, in GitHub:

1. Add each `github_variables` value as a repository Actions variable, plus
   `GCP_ZONE` (for example `us-central1-a`) and optionally `DEV_DNS_DOMAIN`.
2. Add each `image_github_variables` value as an Actions variable on
   ns-consult/flyerbase, for its image workflows.
3. Add `GCP_MODEL_EVAL_PROVIDER` and `GCP_MODEL_EVAL_SERVICE_ACCOUNT` from
   `model_eval_github_variables` as Actions variables on ns-consult/flyerbase. Its
   live model eval workflow then runs the agent tests against Gemini on Vertex AI.
4. Create the `dev` environment with required reviewers. Only jobs bound to it can
   impersonate `tofu-apply`.

## Move this root's state into the bucket

State starts local (`bootstrap/terraform.tfstate`, git-ignored). It holds no
secrets, but keep it safe. After the first apply, add `bootstrap/backend.tf`:

```hcl
terraform {
  backend "gcs" {
    bucket = "YOUR-PROJECT-tofu-state"
    prefix = "bootstrap"
  }
}
```

and run `tofu -chdir=bootstrap init -migrate-state`.

The bucket and KMS key have `prevent_destroy`. Destroying the key would make
every encrypted state file unreadable.
