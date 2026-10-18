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
  source = "../../../modules/eks-cluster"

  name                  = local.project.id
  cluster_role_arn      = module.foundation.cluster_role_arn
  subnet_ids            = module.foundation.private_subnet_ids
  management_account_id = local.management_account_id

  node_count = { min = 1, max = 1, desired = 1 }

  private_endpoint = true
  vpc_id           = module.foundation.vpc_id
  vpc_cidr         = module.foundation.vpc_cidr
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
