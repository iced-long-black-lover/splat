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

      # Clusters that serve previews get the preview add-ons from the GitOps repo's addons/,
      # which select on this label and template their Helm values from these annotations
      labels = try(state.outputs.preview_addons, null) == null ? {} : {
        "ssdp.io/preview-addons" = "enabled"
      }
      annotations = try(state.outputs.preview_addons, null) == null ? {} : {
        for key, value in state.outputs.preview_addons : "preview.ssdp.io/${replace(key, "_", "-")}" => value
      }
    }
  }

  subnet_ids       = module.foundation.private_subnet_ids
  cluster_role_arn = module.foundation.cluster_role_arn

  project = {
    id              = "ssdp-factory"
    gitops_repo_url = "https://github.com/iced-long-black-lover/Self-Service-AWS-Developer-Platform-Git-Ops"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "factory",
    "Repo"      = "."
  }
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}


