variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the workload cluster"
  type        = string
}

variable "oidc_issuer" {
  description = "OIDC issuer host of the workload cluster, without the scheme"
  type        = string
}

variable "dns_role_arn" {
  description = "Role in the factory account the controllers assume to change this environment's records"
  type        = string
}
