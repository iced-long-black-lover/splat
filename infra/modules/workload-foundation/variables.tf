variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the workload VPC"
  type        = string
}

variable "public_subnets" {
  description = "Public subnet CIDR per availability zone - EKS needs at least two AZs"
  type        = map(string)
}

variable "private_subnets" {
  description = "Private subnet CIDR per availability zone. When set, nodes run here and the public subnets only hold load balancers and NAT. Must use the same AZs as public_subnets."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for az in keys(var.private_subnets) : contains(keys(var.public_subnets), az)])
    error_message = "Every private subnet AZ needs a public subnet in the same AZ for its NAT gateway."
  }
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
