variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "region" {
  description = "AWS region of the cluster"
  type        = string
}

variable "vpc_id" {
  description = "VPC the bastion runs in"
  type        = string
}

variable "subnet_id" {
  description = "Private subnet for the bastion - it needs outbound internet through NAT for SSM"
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster the bastion administers"
  type        = string
}

variable "cluster_arn" {
  description = "ARN of that cluster"
  type        = string
}

variable "cluster_version" {
  description = "Kubernetes minor version of that cluster, for a matching kubectl"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type of the bastion"
  type        = string
  default     = "t3.micro"
}
