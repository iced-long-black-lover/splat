variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
  type        = string
}

variable "cluster_role_arn" {
  description = "Role the EKS control plane runs as"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the control plane and nodes"
  type        = list(string)
}

variable "argocd_deploy_role_arn" {
  description = "Role ArgoCD assumes to deploy into this cluster"
  type        = string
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
