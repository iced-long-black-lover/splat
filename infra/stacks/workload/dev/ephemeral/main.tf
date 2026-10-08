# ------------------------------------ Data Sources ------------------------------------

data "terraform_remote_state" "persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/dev/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

data "terraform_remote_state" "factory_persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "factory/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ Cluster ------------------------------------

module "cluster" {
  source = "../../../../modules/eks-cluster"

  name                   = local.project.id
  cluster_role_arn       = local.persistent.cluster_role_arn
  subnet_ids             = local.persistent.subnet_ids
  argocd_deploy_role_arn = local.persistent.argocd_cross_account_deploy_role_arn

  //! Always use one node, we are poor
  node_count = { min = 1, max = 1, desired = 1 }
}

# ------------------------------------ Preview Environments ------------------------------------

module "preview" {
  source = "../../../../modules/preview-environment"

  name              = local.project.id
  region            = local.region
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer

  preview_domain         = "preview.tkpham.com"
  preview_hosted_zone_id = data.terraform_remote_state.factory_persistent.outputs.preview_hosted_zone_id
  preview_dns_role_arn   = data.terraform_remote_state.factory_persistent.outputs.workload_preview_dns_role_arn
  txt_owner_id           = "ssdp-workload-${local.env}"

  # The Helm releases need running nodes
  depends_on = [module.cluster]
}
