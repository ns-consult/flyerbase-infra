variable "project_id" {
  description = "Google Cloud project id."
  type        = string
}

variable "region" {
  description = "Region for the state bucket and KMS key ring. Use the cluster's region."
  type        = string
}

variable "github_repository" {
  type    = string
  default = "ns-consult/flyerbase-infra"
}

variable "github_repository_id" {
  description = "Numeric id of the GitHub repo, from `gh api repos/OWNER/NAME --jq .id`."
  type        = string
  default     = null
}

variable "apply_environment" {
  type    = string
  default = "dev"
}
