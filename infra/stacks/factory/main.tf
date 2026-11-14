# ------------------------------------ Data Sources ------------------------------------ 

# Each workload environment is its own stack under stacks/workload/<env>/
data "terraform_remote_state" "workload" {
  for_each = local.workload_envs

  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/${each.key}/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# Shared resources such as the platform ECR repository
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
  source = "../../modules/foundation"

  name = local.project.id
  tags = local.tags
}

# ------------------------------------ EKS Cluster ------------------------------------

module "cluster" {
  source = "../../modules/cluster"

  name             = local.project.id
  cluster_role_arn = local.cluster_role_arn
  subnet_ids       = local.subnet_ids

  node_count = { min = 2, max = 2, desired = 2 }
}

# ------------------------------------ ArgoCD ------------------------------------

module "argocd" {
  source = "../../modules/argocd"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer

  gitops_repo_url     = local.project.gitops_repo_url
  git_credentials_url = "https://github.com/iced-long-black-lover"
  git_username        = "iced-long-black-lover"
  git_pat             = var.git_pat

  managed_clusters = local.workload_clusters

  self_cluster = {
    name   = "factory"
    labels = local.addon_labels.factory
    annotations = {
      "ssdp.io/env"                       = "factory"
      "ssdp.io/kargo-controller-role-arn" = module.kargo.controller_role_arn
      "ssdp.io/cluster-name"              = module.cluster.cluster_name
      "ssdp.io/region"                    = "ap-southeast-2"
      "ssdp.io/zone-domain"               = "ssdp.tkpham.com"
      "ssdp.io/platform-domain"           = "platform.ssdp.tkpham.com"
      "ssdp.io/hosted-zone-id"            = data.terraform_remote_state.shared.outputs.ssdp_hosted_zone_id
      "ssdp.io/dns-role-arn"              = data.terraform_remote_state.shared.outputs.workload_dns_role_arns["factory"]
      "ssdp.io/external-dns-role-arn"     = module.dns_irsa.external_dns_role_arn
      "ssdp.io/cert-manager-role-arn"     = module.dns_irsa.cert_manager_role_arn
      "ssdp.io/txt-owner-id"              = "ssdp-factory"
      "ssdp.io/external-secrets-role-arn" = module.external_secrets.controller_role_arn
    }
  }

  # The Helm releases need running nodes
  depends_on = [module.cluster]
}

# ------------------------------------ Kargo ------------------------------------

module "kargo" {
  source = "../../modules/kargo"

  name               = local.project.id
  oidc_provider_arn  = module.cluster.oidc_provider_arn
  oidc_issuer        = module.cluster.oidc_issuer
  ecr_repository_arn = data.terraform_remote_state.shared.outputs.ecr_repository_arn

  git_credentials_url = "https://github.com/iced-long-black-lover"
  git_username        = "iced-long-black-lover"
  git_pat             = var.git_pat

  depends_on = [module.cluster]
}

# ------------------------------------ prd Peering ------------------------------------

# The prd cluster API is private, so ArgoCD reaches it over this peering.
# Skipped while the prd stack has no VPC.
locals {
  prd_vpc = try(data.terraform_remote_state.workload["prd"].outputs.vpc, null)
}

resource "aws_vpc_peering_connection" "prd" {
  count = local.prd_vpc == null ? 0 : 1

  vpc_id        = module.foundation.vpc_id
  peer_vpc_id   = local.prd_vpc.id
  peer_owner_id = "501430758217"

  tags = merge(local.tags, { Name = "${local.project.id}-to-prd" })
}

resource "aws_vpc_peering_connection_accepter" "prd" {
  count    = local.prd_vpc == null ? 0 : 1
  provider = aws.prd

  vpc_peering_connection_id = aws_vpc_peering_connection.prd[0].id
  auto_accept               = true

  tags = merge(local.tags, { Name = "${local.project.id}-to-prd" })
}

resource "aws_route" "factory_to_prd" {
  for_each = local.prd_vpc == null ? {} : { for i, id in module.foundation.private_route_table_ids : i => id }

  route_table_id            = each.value
  destination_cidr_block    = local.prd_vpc.cidr
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.prd[0].id
}

resource "aws_route" "prd_to_factory" {
  for_each = local.prd_vpc == null ? {} : { for i, id in local.prd_vpc.private_route_table_ids : i => id }
  provider = aws.prd

  route_table_id            = each.value
  destination_cidr_block    = module.foundation.vpc_cidr
  vpc_peering_connection_id = aws_vpc_peering_connection_accepter.prd[0].id
}

# ------------------------------------ Platform UIs ------------------------------------

module "dns_irsa" {
  source = "../../modules/dns-irsa"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  dns_role_arn      = data.terraform_remote_state.shared.outputs.workload_dns_role_arns["factory"]
}

module "external_secrets" {
  source = "../../modules/external-secrets"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer
  secret_prefixes   = ["ssdp/factory/"]
}
