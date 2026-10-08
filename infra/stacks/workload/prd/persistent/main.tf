module "foundation" {
  source = "../../../../modules/workload-foundation"

  name            = local.project.id
  vpc_cidr        = local.vpc_cidr
  public_subnets  = local.public_subnets
  private_subnets = local.private_subnets

  management_account_id = local.management_account_id
  tags                  = local.tags
}
