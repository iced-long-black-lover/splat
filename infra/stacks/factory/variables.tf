locals {
  workload_envs = toset(["dev", "prd"])

  addons = {
    factory = ["cert-manager", "cert-issuer", "external-dns", "envoy-gateway", "gateway", "external-secrets", "kargo", "backstage"]
    dev     = ["cert-manager", "cert-issuer", "external-dns", "envoy-gateway", "gateway", "kyverno", "kyverno-policies", "karpenter", "karpenter-nodes", "metrics-server", "external-secrets", "k8s-monitoring"]
    prd     = ["cert-manager", "cert-issuer", "external-dns", "envoy-gateway", "gateway", "kyverno", "kyverno-policies", "karpenter", "karpenter-nodes", "metrics-server", "external-secrets", "k8s-monitoring"]
  }
  addon_labels = {
    for kind, names in local.addons : kind => { for name in names : "addons.ssdp.io/${name}" => "enabled" }
  }

  # Workload clusters ArgoCD deploys into. ArgoCD requires a unique cluster name, and the EKS
  # cluster names are identical across workload accounts, so the environment names it.
  # An environment whose stack has no cluster is skipped, so the factory can still be planned
  # and destroyed after a workload stack was destroyed first.
  workload_clusters = {
    for env, state in data.terraform_remote_state.workload : "workload-cluster-${env}" => {
      cluster_name    = state.outputs.cluster_name
      endpoint        = state.outputs.cluster_endpoint
      ca_data         = state.outputs.cluster_ca_data
      deploy_role_arn = state.outputs.argocd_cross_account_deploy_role_arn

      labels = try(state.outputs.addon_settings, null) == null ? {} : local.addon_labels[env]
      annotations = try(state.outputs.addon_settings, null) == null ? {} : {
        for key, value in state.outputs.addon_settings : "ssdp.io/${replace(key, "_", "-")}" => value
      }
    } if try(state.outputs.cluster_name, null) != null
  }

  subnet_ids       = module.foundation.private_subnet_ids
  cluster_role_arn = module.foundation.cluster_role_arn

  project = {
    id              = "ssdp-factory"
    gitops_repo_url = "https://github.com/iced-long-black-lover/self-service-developer-platform-gitops"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "factory",
  }
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}


