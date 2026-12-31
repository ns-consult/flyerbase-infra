variable "project_id" {
  type = string
}

variable "github_repository" {
  description = "owner/name of the repo whose workflows may authenticate."
  type        = string
  default     = "ns-consult/flyerbase-infra"
}

variable "github_repository_id" {
  description = "Numeric GitHub repository id. Pinning it stops a deleted-and-recreated repo of the same name from inheriting access. Null matches by name only."
  type        = string
  default     = null
}

variable "pool_id" {
  type    = string
  default = "github"
}

variable "apply_environment" {
  description = "GitHub environment whose jobs may impersonate the apply account. Protect it with required reviewers."
  type        = string
  default     = "dev"
}

variable "plan_roles" {
  description = "Project roles for the read-only plan account used on pull requests."
  type        = list(string)
  default = [
    "roles/viewer",
    "roles/iam.securityReviewer",
  ]
}

variable "apply_roles" {
  description = "Project roles for the apply account. Enough to manage what envs/dev creates, short of Owner."
  type        = list(string)
  default = [
    "roles/container.admin",
    "roles/compute.networkAdmin",
    "roles/compute.securityAdmin",
    "roles/iam.serviceAccountAdmin",
    "roles/iam.serviceAccountUser",
    "roles/resourcemanager.projectIamAdmin",
    "roles/storage.admin",
    "roles/storage.hmacKeyAdmin",
    "roles/dns.admin",
  ]
}

variable "state_bucket" {
  description = "Name of the state bucket. Both accounts need object access to it."
  type        = string
}

variable "state_kms_key" {
  description = "Cloud KMS key id that encrypts state. Both accounts need to encrypt and decrypt with it."
  type        = string
}
