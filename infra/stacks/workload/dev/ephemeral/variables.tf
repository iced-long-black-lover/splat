locals {
  env        = "dev"
  account_id = "374222725145"
  profile    = "personal-dev"
  region     = "ap-southeast-2"

  persistent = data.terraform_remote_state.persistent.outputs

  project = {
    id = "ssdp-workload"
  }
}
