variable "name" {
  description = "Prefix for resource names, e.g. splat-factory"
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster ArgoCD runs in, the principal of its IRSA role"
  type        = string
}

variable "oidc_issuer" {
  description = "OIDC issuer host of that cluster without the scheme, the prefix of IRSA condition keys"
  type        = string
}

variable "gitops_repo_url" {
  description = "Repository the root app syncs"
  type        = string
}

variable "gitops_revision" {
  description = "Branch, tag or commit of the repository the root app syncs"
  type        = string
  default     = "main"
}

variable "gitops_path" {
  description = "Directory in the repository holding the ArgoCD applications"
  type        = string
  default     = "."
}

variable "git_credentials_url" {
  description = "URL prefix the GitHub credentials apply to, e.g. a GitHub organisation"
  type        = string
}

variable "git_username" {
  description = "Username sent with the token. GitHub authenticates on the token alone, so any non-empty value works."
  type        = string
}

variable "git_pat" {
  description = "GitHub token ArgoCD uses to read repositories and pull requests"
  type        = string
  sensitive   = true
}

variable "managed_clusters" {
  description = <<-EOT
    Other clusters ArgoCD deploys into, keyed by the name ArgoCD shows. Each needs a role ArgoCD can assume.
    Labels and annotations go on the cluster's registration, where ApplicationSets select and template from them.
  EOT
  type = map(object({
    cluster_name    = string
    endpoint        = string
    ca_data         = string
    deploy_role_arn = string
    labels          = optional(map(string), {})
    annotations     = optional(map(string), {})
  }))
  default = {}
}

variable "self_cluster" {
  description = "Name, labels and annotations of the cluster ArgoCD runs in, so ApplicationSets can match it"
  type = object({
    name        = string
    labels      = optional(map(string), {})
    annotations = optional(map(string), {})
  })
}
