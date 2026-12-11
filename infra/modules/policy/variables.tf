variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster"
  type        = string
}

variable "oidc_issuer" {
  description = "OIDC issuer URL of the cluster, without https://"
  type        = string
}

variable "ecr_repository_arn" {
  description = "ECR repository holding the signed app images"
  type        = string
}
