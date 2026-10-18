locals {
  workload_envs = toset(["dev"]) // Add "prd" once stacks/workload/prd is applied

  workload_clusters = {
    for env, state in data.terraform_remote_state.workload : env => {
      name     = state.outputs.cluster_name
      endpoint = state.outputs.cluster_endpoint
      ca_data  = state.outputs.cluster_ca_data
    }
  }

  argocd_cross_account_deploy_role_arns = {
    for env, state in data.terraform_remote_state.workload :
    env => state.outputs.argocd_cross_account_deploy_role_arn
  }

  root_app_chart    = "${path.module}/../../charts/root-app"
  cert_issuer_chart = "${path.module}/../../charts/cert-issuer"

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


