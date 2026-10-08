locals {
  env        = "dev"
  account_id = "374222725145"
  profile    = "personal-dev"

  management_account_id = "418272797740"

  vpc_cidr = "10.0.0.0/16"
  public_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/dev/persistent",
    "Repo"      = "."
  }
}
