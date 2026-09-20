# Reads the persistent stack's outputs. This is also what enforces ordering:
# the ephemeral stack cannot plan until persistent has been applied.
#
# Using a local backend while state is on disk. When state moves to S3, swap
# this for:
#   backend = "s3"
#   config = { bucket = "...", key = "persistent/terraform.tfstate", region = "ap-southeast-2" }
data "terraform_remote_state" "persistent" {
  backend = "local"

  config = {
    path = "../persistent/terraform.tfstate"
  }
}

locals {
  vpc_id           = data.terraform_remote_state.persistent.outputs.vpc_id
  subnet_ids       = data.terraform_remote_state.persistent.outputs.subnet_ids
  cluster_role_arn = data.terraform_remote_state.persistent.outputs.cluster_role_arn
}
