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

  node_count = { min = 1, max = 1, desired = 1 }
}

# ------------------------------------ DNS ------------------------------------

module "dns" {
  source = "../../../modules/dns"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  dns_role_arn      = data.terraform_remote_state.shared.outputs.workload_dns_role_arns[local.env]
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
  secret_prefixes   = ["splat/${local.env}/", "splat/preview/", "splat/platform/"]
}
