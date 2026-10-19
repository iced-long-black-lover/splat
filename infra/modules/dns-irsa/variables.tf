variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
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

variable "preview_dns_role_arn" {
  description = "Factory role the controllers assume to write into the preview zone"
  type        = string
}
