variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
  type        = string
}

variable "region" {
  description = "AWS region external-dns calls Route53 from"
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

variable "preview_domain" {
  description = "Domain previews are served under, e.g. preview.tkpham.com"
  type        = string
}

variable "preview_hosted_zone_id" {
  description = "Route53 zone in the factory account that holds preview records"
  type        = string
}

variable "preview_dns_role_arn" {
  description = "Factory role the controllers assume to write into the preview zone"
  type        = string
}

variable "txt_owner_id" {
  description = "external-dns ownership ID, unique per cluster writing to the preview zone"
  type        = string
}
