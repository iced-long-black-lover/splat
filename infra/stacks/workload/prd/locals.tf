locals {
  env        = "prd"
  account_id = "501430758217"
  profile    = "personal-prd"
  region     = "ap-southeast-2"

  management_account_id = "418272797740"

  vpc_cidr = "10.2.0.0/16"

  factory_vpc_cidr = "10.0.0.0/16"

  public_subnets = {
    "ap-southeast-2a" = "10.2.0.0/24"
    "ap-southeast-2b" = "10.2.1.0/24"
  }

  private_subnets = {
    "ap-southeast-2a" = "10.2.16.0/20"
    "ap-southeast-2b" = "10.2.32.0/20"
  }

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/prd",
    "Repo"      = "."
  }
}
