variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the workload VPC"
  type        = string
}

variable "subnets" {
  description = "Public subnet CIDR per availability zone - EKS needs at least two AZs"
  type        = map(string)
}

variable "management_account_id" {
  description = "Factory account whose ArgoCD may assume the deploy role"
  type        = string
}

variable "tags" {
  description = "Tags applied to the network resources"
  type        = map(string)
  default     = {}
}
