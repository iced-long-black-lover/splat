variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the control plane and nodes"
  type        = list(string)
}

variable "management_account_id" {
  description = "Factory account whose ArgoCD may assume the deploy role. Leave null for a cluster ArgoCD does not deploy into."
  type        = string
  default     = null
}

variable "instance_types" {
  description = "EC2 instance types of the default node group"
  type        = list(string)
  default     = ["t3.medium"]
}

variable "disk_size" {
  description = "Node root volume size in GiB"
  type        = number
  default     = 20
}

variable "node_count" {
  description = "Size of the default node group"
  type = object({
    min     = number
    max     = number
    desired = number
  })
  default = { min = 1, max = 1, desired = 1 }
}

variable "private_endpoint" {
  description = "Serve the Kubernetes API only inside the VPC, allowing HTTPS from vpc_cidr"
  type        = bool
  default     = false
}

variable "vpc_id" {
  description = "VPC of the cluster, required with private_endpoint"
  type        = string
  default     = null
}

variable "vpc_cidr" {
  description = "CIDR allowed to reach the private API endpoint, required with private_endpoint"
  type        = string
  default     = null
}

variable "api_allowed_cidrs" {
  description = "Other CIDRs allowed to reach the private API endpoint, such as a peered VPC"
  type        = list(string)
  default     = []
}

variable "prefix_delegation" {
  description = "Allow more IP addresses on each node. See https://docs.aws.amazon.com/eks/latest/userguide/cni-increase-ip-addresses.html"
  type        = bool
  default     = true
}
