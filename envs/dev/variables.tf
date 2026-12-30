variable "project_id" {
  description = "Google Cloud project id."
  type        = string
}

variable "region" {
  description = "Region for the network, buckets and NAT, such as us-central1."
  type        = string
}

variable "zone" {
  description = "Zone for the zonal dev cluster, inside region, such as us-central1-a."
  type        = string
}

variable "state_bucket" {
  description = "State bucket from the bootstrap root."
  type        = string
}

variable "state_kms_key" {
  description = "KMS key id from the bootstrap root."
  type        = string
}

variable "name" {
  type    = string
  default = "flyerbase-dev"
}

variable "machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "master_authorized_networks" {
  type = list(object({
    cidr_block   = string
    display_name = string
  }))
  default = []
}

variable "dns_domain" {
  description = "Domain for the dev zone, such as dev.flyerbase.example. Null skips DNS."
  type        = string
  default     = null
}

variable "platform_repo_url" {
  description = "Git URL Argo CD syncs deploy/argocd from. The repo is private, so Argo CD reads it over SSH with a read-only deploy key (see envs/dev/README.md, #6)."
  type        = string
  default     = "git@github.com:ns-consult/flyerbase.git"
}

variable "gateway_address" {
  description = "Public address of the gateway of all public sites. It is in public DNS too."
  type        = string
  default     = "34.26.96.247"
}
