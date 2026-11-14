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

  name                         = local.project.id
  vpc_cidr                     = local.vpc_cidr
  vpc_public_subnets_cidr_map  = local.public_subnets
  vpc_private_subnets_cidr_map = local.private_subnets

  tags = local.tags
}

# ------------------------------------ Cluster ------------------------------------

module "cluster" {
  source = "../../../modules/cluster"

  name                  = local.project.id
  cluster_role_arn      = module.foundation.cluster_role_arn
  subnet_ids            = module.foundation.private_subnet_ids
  management_account_id = local.management_account_id

  node_count = { min = 2, max = 2, desired = 2 }

  private_endpoint = true
  vpc_id           = module.foundation.vpc_id
  vpc_cidr         = module.foundation.vpc_cidr

  api_allowed_cidrs = [local.factory_vpc_cidr]
}

# ------------------------------------ Add-ons ------------------------------------

module "dns_irsa" {
  source = "../../../modules/dns-irsa"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  dns_role_arn      = data.terraform_remote_state.shared.outputs.workload_dns_role_arns[local.env]
}


# ------------------------------------ Bastion ------------------------------------

module "bastion" {
  source = "../../../modules/bastion"

  name            = local.project.id
  region          = local.region
  vpc_id          = module.foundation.vpc_id
  subnet_id       = module.foundation.private_subnet_ids[0]
  cluster_name    = module.cluster.cluster_name
  cluster_arn     = module.cluster.cluster_arn
  cluster_version = module.cluster.cluster_version
}

# ------------------------------------ Karpenter ------------------------------------

module "karpenter" {
  source = "../../../modules/karpenter"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  cluster_name      = module.cluster.cluster_name
  cluster_arn       = module.cluster.cluster_arn
  node_role_arn     = module.cluster.node_role_arn
}

# ------------------------------------ Kyverno ------------------------------------

module "kyverno" {
  source = "../../../modules/kyverno"

  name               = local.project.id
  oidc_provider_arn  = module.cluster.oidc_provider_arn
  oidc_issuer        = module.cluster.oidc_issuer
  ecr_repository_arn = data.terraform_remote_state.shared.outputs.ecr_repository_arn
}

# ------------------------------------ External Secrets ------------------------------------

module "external_secrets" {
  source = "../../../modules/external-secrets"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  secret_prefixes   = ["ssdp/${local.env}/", "ssdp/platform/"]
}
