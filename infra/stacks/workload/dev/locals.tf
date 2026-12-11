locals {
  env        = "dev"
  account_id = module.config.accounts[local.env].id
  profile    = module.config.accounts[local.env].profile
  region     = module.config.region

  management_account_id = module.config.accounts.factory.id

  vpc_cidr = "10.1.0.0/16"

  public_subnets = {
    "a" = "10.1.0.0/24"
    "b" = "10.1.1.0/24"
  }

  private_subnets = {
    "a" = "10.1.32.0/19"
    "b" = "10.1.64.0/19"
  }

  project = {
    id = "splat-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/dev",
  }
}
