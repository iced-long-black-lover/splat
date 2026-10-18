locals {
  workload_envs = toset(["dev"]) // Add "prd" once stacks/workload/prd is applied

  # Workload clusters ArgoCD deploys into. ArgoCD requires a unique cluster name, and the EKS
  # cluster names are identical across workload accounts, so the environment names it.
  workload_clusters = {
    for env, state in data.terraform_remote_state.workload : "workload-cluster-${env}" => {
      cluster_name    = state.outputs.cluster_name
      endpoint        = state.outputs.cluster_endpoint
      ca_data         = state.outputs.cluster_ca_data
      deploy_role_arn = state.outputs.argocd_cross_account_deploy_role_arn
    }
  }

  cert_issuer_chart = "${path.module}/../../../gitops/charts/cert-issuer"

  subnet_ids       = module.foundation.private_subnet_ids
  cluster_role_arn = module.foundation.cluster_role_arn

  project = {
    id         = "ssdp-factory"
    github_url = "https://github.com/iced-long-black-lover/Self-Service-AWS-Developer-Platform"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "factory",
    "Repo"      = "."
  }

  hostedZoneID = "Z00976962HIKMBIBL8734"

  previewHostedZoneID = data.terraform_remote_state.shared.outputs.preview_hosted_zone_id
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}


