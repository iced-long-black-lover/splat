locals {
  vpc_id           = data.terraform_remote_state.persistent.outputs.vpc_id
  subnet_ids       = data.terraform_remote_state.persistent.outputs.subnet_ids
  cluster_role_arn = data.terraform_remote_state.persistent.outputs.cluster_role_arn
  project = {
    id         = "self-service-developer-platform"
    github_url = "https://github.com/iced-long-black-lover/Self-Service-AWS-Developer-Platform"
  }
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}


