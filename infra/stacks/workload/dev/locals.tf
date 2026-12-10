locals {
  env        = "dev"
  account_id = module.config.accounts[local.env].id
  profile    = module.config.accounts[local.env].profile
  region     = module.config.region

  management_account_id = module.config.accounts.factory.id

  vpc_cidr = "10.1.0.0/16"

  public_subnets = {
    "ap-southeast-2a" = "10.1.0.0/24"
    "ap-southeast-2b" = "10.1.1.0/24"
  }

  private_subnets = {
    "ap-southeast-2a" = "10.1.32.0/19"
    "ap-southeast-2b" = "10.1.64.0/19"
  }

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/dev",
  }
}
