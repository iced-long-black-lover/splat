# ------------------------------------ Config ------------------------------------

module "config" {
  source = "../../../modules/config"
}

# ------------------------------------ Data Sources ------------------------------------

data "terraform_remote_state" "shared" {
  backend = "s3"

  config = merge(module.config.state_backend, { key = "shared/terraform.tfstate" })
}

# ------------------------------------ Network ------------------------------------

module "network" {
  source = "../../../modules/network"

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
  subnet_ids            = module.network.private_subnet_ids
  management_account_id = local.management_account_id

  node_count = { min = 2, max = 2, desired = 2 }

  private_endpoint = true
  vpc_id           = module.network.vpc_id
  vpc_cidr         = module.network.vpc_cidr

  api_allowed_cidrs = [local.factory_vpc_cidr]
}

# ------------------------------------ DNS ------------------------------------

module "dns" {
  source = "../../../modules/dns"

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
  vpc_id          = module.network.vpc_id
  subnet_id       = module.network.private_subnet_ids[0]
  cluster_name    = module.cluster.cluster_name
  cluster_arn     = module.cluster.cluster_arn
  cluster_version = module.cluster.cluster_version
}

# ------------------------------------ Node Autoscaling ------------------------------------

module "node_autoscaling" {
  source = "../../../modules/node-autoscaling"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  cluster_name      = module.cluster.cluster_name
  cluster_arn       = module.cluster.cluster_arn
  node_role_arn     = module.cluster.node_role_arn
}

# ------------------------------------ Policy ------------------------------------

module "policy" {
  source = "../../../modules/policy"

  name               = local.project.id
  oidc_provider_arn  = module.cluster.oidc_provider_arn
  oidc_issuer        = module.cluster.oidc_issuer
  ecr_repository_arn = data.terraform_remote_state.shared.outputs.ecr_repository_arn
}

# ------------------------------------ Secrets ------------------------------------

module "secrets" {
  source = "../../../modules/secrets"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  secret_prefixes   = ["splat/${local.env}/", "splat/platform/"]
}
