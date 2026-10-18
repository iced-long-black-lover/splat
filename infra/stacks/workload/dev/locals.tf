locals {
  env        = "dev"
  account_id = "374222725145"
  profile    = "personal-dev"
  region     = "ap-southeast-2"

  management_account_id = "418272797740"

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/dev",
  }
}
