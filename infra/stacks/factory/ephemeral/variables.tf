locals {
  workload_envs = toset(["dev"]) // Add "prd" once stacks/workload/prd is applied

  workload_clusters = {
    for env, state in data.terraform_remote_state.workload_ephemeral : env => {
      name     = state.outputs.cluster_name
      endpoint = state.outputs.cluster_endpoint
      ca_data  = state.outputs.cluster_ca_data
    }
  }

  argocd_cross_account_deploy_role_arns = {
    for env, state in data.terraform_remote_state.workload_persistent :
    env => state.outputs.argocd_cross_account_deploy_role_arn
  }

  root_app_chart    = "${path.module}/../../../charts/root-app"
  cert_issuer_chart = "${path.module}/../../../charts/cert-issuer"


  vpc_id           = data.terraform_remote_state.persistent.outputs.vpc_id
  subnet_ids       = data.terraform_remote_state.persistent.outputs.subnet_ids
  cluster_role_arn = data.terraform_remote_state.persistent.outputs.cluster_role_arn
  project = {
    id         = "ssdp-factory"
    github_url = "https://github.com/iced-long-black-lover/Self-Service-AWS-Developer-Platform"
  }

  hostedZoneID = "Z00976962HIKMBIBL8734"

  previewHostedZoneID = data.terraform_remote_state.persistent.outputs.preview_hosted_zone_id
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}


