variable "name" {
  description = "Prefix for resource names, e.g. ssdp-factory"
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

variable "ecr_repository_arn" {
  description = "ECR repository the controller watches for new app images"
  type        = string
}
