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

variable "image_repository" {
  description = "GitHub repo (OWNER/NAME) whose main-branch workflows may push images to Artifact Registry."
  type        = string
  default     = "ns-consult/flyerbase"
}

variable "image_repository_id" {
  description = "Numeric id of image_repository, from `gh api repos/OWNER/NAME --jq .id`. Pinning the id stops a renamed or recreated repo from inheriting access."
  type        = string
  default     = null
}

variable "hosted_repository" {
  description = "GitHub repo (OWNER/NAME) whose main-branch workflows may push the hosted Flyerbase's dashboard image."
  type        = string
  default     = "ns-consult/flyerbase-cloud"
}

variable "hosted_repository_id" {
  description = "Numeric id of hosted_repository, like image_repository_id."
  type        = string
  default     = "1518448623"
}
