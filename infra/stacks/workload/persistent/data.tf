variable "aws_account_id" {
  description = "AWS workload account id to deploy the stack onto"
  type        = string
}

variable "aws_profile_name" {
  description = "AWS CLI profile to be used to manage & deploy the stack"
  type        = string
}

locals {
  management_account_id = "418272797740"

  platform_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }

  project = {
    id = "self-service-developer-platform"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/persistent",
    "Repo"      = "."
  }
}



