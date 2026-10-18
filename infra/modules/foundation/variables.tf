variable "name" {
  description = "Prefix for resource names, e.g. ssdp-workload"
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block of the VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "vpc_public_subnets_cidr_map" {
  description = "Map zones to CIDR blocks for public subnets"
  type        = map(string)
  default = {
    # 254 public hosts are enough 
    "ap-southeast-2a" : "10.0.0.0/24"
    "ap-southeast-2b" : "10.0.1.0/24"
  }
}

variable "vpc_private_subnets_cidr_map" {
  description = "Map zones to CIDR blocks for private subnets"
  type        = map(string)
  default = {
    # Subnetting to maximise the number of hosts 
    "ap-southeast-2a" : "10.0.32.0/19"
    "ap-southeast-2b" : "10.0.64.0/19"
  }
}

variable "tags" {
  description = "Tags applied to the network resources"
  type        = map(string)
  default = {
    "module" : "foundation"
  }
}
