variable "project_id" {
  description = "Google Cloud project id. Give production a project of its own."
  type        = string
}

variable "name" {
  description = "Name of the cluster, and prefix of the network and the buckets."
  type        = string
  default     = "flyerbase-prod"
}

variable "region" {
  description = "Region of the cluster, such as us-central1."
  type        = string
}

variable "zones" {
  description = "Three zones of the region for the nodes, such as us-central1-a, -b and -c."
  type        = list(string)

  validation {
    condition     = length(distinct(var.zones)) == 3 && alltrue([for z in var.zones : startswith(z, "${var.region}-")])
    error_message = "zones needs three different zones of the region: NATS and Postgres keep a copy in each."
  }
}

variable "backup_region" {
  description = "Region of the backups and of the event log's archive, another than region, such as us-east1."
  type        = string

  validation {
    condition     = lower(var.backup_region) != lower(var.region)
    error_message = "backup_region has to be another region, or a lost region takes the backups with it."
  }
}

variable "files_location" {
  description = "Where users' files are. A multi-region such as US or EU has them in two regions at least; a single region is cheaper, and the files are gone with it."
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

variable "master_authorized_networks" {
  description = "Who may reach the control plane's public address: your office, your VPN, your CI."
  type = list(object({
    cidr_block   = string
    display_name = string
  }))

  validation {
    condition     = length(var.master_authorized_networks) > 0 && !contains(var.master_authorized_networks[*].cidr_block, "0.0.0.0/0")
    error_message = "master_authorized_networks needs at least one network, and not the whole internet."
  }
}

variable "machine_type" {
  type    = string
  default = "e2-standard-4"
}

variable "nodes_per_zone" {
  description = "The fewest nodes in each zone. With two, a node that is being replaced doesn't take its zone's copies with it."
  type        = number
  default     = 2
}

variable "max_nodes_per_zone" {
  description = "The most nodes in each zone. Leave room: when a zone is lost, the other two take over what it ran."
  type        = number
  default     = 4

  validation {
    condition     = var.max_nodes_per_zone > var.nodes_per_zone
    error_message = "max_nodes_per_zone has to be more than nodes_per_zone, or a lost zone's work has nowhere to go."
  }
}

variable "sandbox_pool" {
  description = "Nodes for code that agents write (gVisor), as in the gke-cluster module. Null means none."
  type = object({
    machine_type   = optional(string, "e2-standard-2")
    min_node_count = optional(number, 0)
    max_node_count = optional(number, 3)
    disk_size_gb   = optional(number)
  })
  default = null
}

variable "postgres_service_accounts" {
  description = "Kubernetes service accounts (namespace/name) that write Postgres backups: {release}-pg in the namespace of each environment."
  type        = list(string)
  default     = ["fb-acme-prod/flyerbase-pg"]
}

variable "backup_retention_days" {
  description = "How long nobody can delete a backup for good. Less than the 21 days after which Barman deletes it."
  type        = number
  default     = 14

  validation {
    condition     = var.backup_retention_days >= 1 && var.backup_retention_days <= 21
    error_message = "backup_retention_days is 1 to 21, or backups outlive the 30 days in which an erased person has to be gone."
  }
}

variable "lock_backups" {
  description = "Lock backup_retention_days. This can NEVER be undone: not by you, not by Google. Turn it on once a backup and a restore have worked."
  type        = bool
  default     = false
}

variable "dns_domain" {
  description = "Domain for a Cloud DNS zone, such as flyerbase.example. Null skips DNS."
  type        = string
  default     = null
}

variable "vertex_users" {
  description = "Kubernetes service accounts (namespace/name) that may call Vertex AI: the model gateway, if you run agents on Gemini."
  type        = list(string)
  default     = []
}

variable "platform_repo_url" {
  description = "Git URL of your own repository with Argo CD applications. Null installs Argo CD alone."
  type        = string
  default     = null
}

variable "platform_repo_revision" {
  description = "What of it to run. A tag changes only when you say so."
  type        = string
  default     = "main"
}

variable "platform_repo_path" {
  type    = string
  default = "deploy/argocd"
}
