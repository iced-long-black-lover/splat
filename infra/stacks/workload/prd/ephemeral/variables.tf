locals {
  env        = "prd"
  account_id = "501430758217"
  profile    = "personal-prd"
  region     = "ap-southeast-2"

  persistent = data.terraform_remote_state.persistent.outputs

  project = {
    id = "ssdp-workload"
  }
}
