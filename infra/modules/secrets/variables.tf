variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster"
  type        = string
}

variable "oidc_issuer" {
  description = "OIDC issuer host of that cluster without the scheme, the prefix of IRSA condition keys"
  type        = string
}

variable "secret_prefixes" {
  description = "Name prefixes of the Secrets Manager secrets the cluster may read, e.g. [\"splat/dev/\"]"
  type        = list(string)
}
