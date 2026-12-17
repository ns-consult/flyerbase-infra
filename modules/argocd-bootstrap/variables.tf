variable "argocd_chart_version" {
  description = "argo-cd Helm chart version."
  type        = string
  default     = "10.20.12"
}

variable "argocd_apps_chart_version" {
  description = "argocd-apps Helm chart version."
  type        = string
  default     = "2.0.2"
}

variable "platform_repo_url" {
  description = "Git URL of the flyerbase repo. Null installs Argo CD without a root app, until the repo has a deploy/ path."
  type        = string
  default     = null
}

variable "platform_repo_revision" {
  type    = string
  default = "main"
}

variable "platform_repo_path" {
  description = "Path to the app-of-apps in the flyerbase repo."
  type        = string
  default     = "deploy/argocd"
}

variable "cluster_name" {
  description = "Name of the in-cluster destination in Argo CD."
  type        = string
  default     = "in-cluster"
}

variable "cluster_labels" {
  description = "Labels on the in-cluster cluster secret, for ApplicationSet cluster generator selectors (for example env = dev)."
  type        = map(string)
  default     = {}
}

variable "cluster_annotations" {
  description = "Annotations on the in-cluster cluster secret. Cloud modules pass bucket names and DNS facts here."
  type        = map(string)
  default     = {}
}
