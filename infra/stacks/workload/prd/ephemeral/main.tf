# ------------------------------------ Data Sources ------------------------------------

data "terraform_remote_state" "persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/prd/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ Cluster ------------------------------------

# Prod deliberately has no preview environment - only merged code is deployed here
module "cluster" {
  source = "../../../../modules/eks-cluster"

  name                   = local.project.id
  cluster_role_arn       = local.persistent.cluster_role_arn
  subnet_ids             = local.persistent.subnet_ids
  argocd_deploy_role_arn = local.persistent.argocd_cross_account_deploy_role_arn

  node_count = { min = 1, max = 1, desired = 1 }
}
