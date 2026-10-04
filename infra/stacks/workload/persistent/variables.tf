locals {
  env = terraform.workspace

  envs = {
    dev = { account_id = "374222725145", profile = "personal-dev" }
    qas = { account_id = "", profile = "personal-qas" }
    prd = { account_id = "501430758217", profile = "personal-prd" }
  }

  profile = local.envs[local.env].profile

  management_account_id = "418272797740"

  platform_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }

  project = {
    id = "ssdp-workload"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "workload/persistent",
    "Repo"      = "."
  }
}
