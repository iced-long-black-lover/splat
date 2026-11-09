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

  node_count = { min = 1, max = 1, desired = 1 }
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
      "ssdp.io/kargo-controller-role-arn" = module.kargo.controller_role_arn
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
