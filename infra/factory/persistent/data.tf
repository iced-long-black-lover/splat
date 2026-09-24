locals {
  workload_account_ids = {
    dev = "374222725145"
    prd = "501430758217"
  }

  platform_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }

  project = {
    id = "self-service-developer-platform"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "factory/persistent",
    "Repo"      = "."
  }
}


