variable "aws_account_id" {
  description = "AWS workload account id to deploy the stack onto"
  type        = string
}

variable "aws_profile_name" {
  description = "AWS CLI profile to be used to manage & deploy the stack"
  type        = string
}


data "terraform_remote_state" "persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-${var.aws_account_id}-ap-southeast-2-an"
    key     = "workload/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = var.aws_profile_name
  }
}

data "aws_caller_identity" "current" {}

locals {
  vpc_id           = data.terraform_remote_state.persistent.outputs.vpc_id
  subnet_ids       = data.terraform_remote_state.persistent.outputs.subnet_ids
  cluster_role_arn = data.terraform_remote_state.persistent.outputs.cluster_role_arn

  cluster_node_role_arn = data.terraform_remote_state.persistent.outputs.cluster_node_role_arn

  argocd_cross_account_deploy_role_arn = data.terraform_remote_state.persistent.outputs.argocd_cross_account_deploy_role_arn

  project = {
    id = "self-service-developer-platform"
  }
}
