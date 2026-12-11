variable "name" {
  description = "Prefix for resource names, e.g. splat-workload"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_public_subnets_cidr_map" {
  description = "Map zone letters, such as a, to CIDR blocks for public subnets"
  type        = map(string)
  default = {
    "a" : "10.0.0.0/24"
    "b" : "10.0.1.0/24"
  }
}

variable "vpc_private_subnets_cidr_map" {
  description = "Map zone letters, such as a, to CIDR blocks for private subnets"
  type        = map(string)
  default = {
    "a" : "10.0.32.0/19"
    "b" : "10.0.64.0/19"
  }
}

variable "tags" {
  description = "Tags applied to the network resources"
  type        = map(string)
  default = {
    "module" : "network"
  }
}
