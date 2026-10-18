# ------------------------------------ Data Sources ------------------------------------

data "terraform_remote_state" "shared" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "shared/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ Foundation ------------------------------------

module "foundation" {
  source = "../../../modules/foundation"

  name = local.project.id
  tags = local.tags
}

# ------------------------------------ Cluster ------------------------------------

module "cluster" {
  source = "../../../modules/eks-cluster"

  name                  = local.project.id
  cluster_role_arn      = module.foundation.cluster_role_arn
  subnet_ids            = module.foundation.private_subnet_ids
  management_account_id = local.management_account_id

  //! Always use one node, we are poor
  node_count = { min = 1, max = 1, desired = 1 }
}


# ------------------------------------ Preview Environments ------------------------------------

module "preview" {
  source = "../../../modules/preview-environment"

  name              = local.project.id
  region            = local.region
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer

  preview_domain         = "preview.tkpham.com"
  preview_hosted_zone_id = data.terraform_remote_state.shared.outputs.preview_hosted_zone_id
  preview_dns_role_arn   = data.terraform_remote_state.shared.outputs.workload_preview_dns_role_arn
  txt_owner_id           = "ssdp-workload-${local.env}"

  # The Helm releases need running nodes
  depends_on = [module.cluster]
}
