variable "name" {
  description = "Prefix for resource names, e.g. splat-factory"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the factory cluster's IAM OIDC provider, trusted by the controller's role"
  type        = string
}

variable "oidc_issuer" {
  description = "Factory cluster OIDC issuer host without the scheme"
  type        = string
}

variable "git_credentials_url" {
  description = "GitHub organisation URL whose repositories Kargo may clone and push to"
  type        = string
}

variable "git_username" {
  description = "GitHub username that owns git_pat"
  type        = string
}

variable "git_pat" {
  description = "GitHub token Kargo uses to clone app repos and push promotions to the GitOps repo"
  type        = string
  sensitive   = true
}

variable "ecr_repository_arn" {
  description = "ECR repository the controller watches for new app images"
  type        = string
}
