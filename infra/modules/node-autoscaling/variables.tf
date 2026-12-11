variable "name" {
  description = "Prefix for resource names, e.g. splat-dev"
  type        = string
}

variable "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster Karpenter runs in, the principal of its IRSA role"
  type        = string
}

variable "oidc_issuer" {
  description = "OIDC issuer host of that cluster without the scheme, the prefix of IRSA condition keys"
  type        = string
}

variable "cluster_name" {
  description = "Name of the EKS cluster whose nodes Karpenter manages"
  type        = string
}

variable "cluster_arn" {
  description = "ARN of that EKS cluster"
  type        = string
}

variable "node_role_arn" {
  description = "IAM role that the nodes Karpenter launches get. It needs an EKS access entry, so the nodes can join the cluster."
  type        = string
}
