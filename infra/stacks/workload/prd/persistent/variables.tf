locals {
  env        = "prd"
  account_id = "501430758217"
  profile    = "personal-prd"

  management_account_id = "418272797740"

  vpc_cidr = "10.1.0.0/16"
  subnets = {
    "ap-southeast-2a" = "10.1.0.0/24"
    "ap-southeast-2b" = "10.1.1.0/24"
  }

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/prd/persistent",
    "Repo"      = "."
  }
}
