output "cluster_name" {
  description = "Name of the workload EKS cluster"
  value       = module.cluster.cluster_name
}

output "cluster_endpoint" {
  description = "API server endpoint ArgoCD connects to"
  value       = module.cluster.cluster_endpoint
}

output "cluster_ca_data" {
  description = "Base64 CA bundle that authenticates the API server"
  value       = module.cluster.cluster_ca_data
}

output "bastion_connect_command" {
  description = "Opens a shell on the bastion, the only way to reach the private cluster API"
  value       = module.bastion.connect_command
}

output "argocd_cross_account_deploy_role_arn" {
  description = "ARN of the role ArgoCD in the factory assumes to deploy into this cluster"
  value       = module.cluster.argocd_deploy_role_arn
}

output "cluster_admin_role_arn" {
  description = "Role to assume for cluster admin access. The API is private, so use it from inside the VPC."
  value       = module.cluster.cluster_admin_role_arn
}

# Read by the factory, which puts these as annotations on this cluster's ArgoCD registration
output "addon_settings" {
  description = "Settings the add-ons need on this cluster"
  value = {
    prd_domain                = "ssdp.tkpham.com"
    zone_domain               = "ssdp.tkpham.com"
    region                    = local.region
    hosted_zone_id            = data.terraform_remote_state.shared.outputs.ssdp_hosted_zone_id
    dns_role_arn              = data.terraform_remote_state.shared.outputs.workload_dns_role_arns[local.env]
    external_dns_role_arn     = module.dns_irsa.external_dns_role_arn
    cert_manager_role_arn     = module.dns_irsa.cert_manager_role_arn
    karpenter_role_arn        = module.karpenter.controller_role_arn
    karpenter_queue_name      = module.karpenter.interruption_queue_name
    kyverno_role_arn          = module.kyverno.admission_controller_role_arn
    external_secrets_role_arn = module.external_secrets.controller_role_arn
    cluster_name              = module.cluster.cluster_name
    node_role_arn             = module.cluster.node_role_arn
    env                       = local.env

    # Must differ from every other external-dns writing to the zone
    txt_owner_id = "ssdp-workload-${local.env}"
  }
}

# Read by the factory, which peers its VPC with this one
output "vpc" {
  description = "VPC of the cluster, and its private route tables, for the factory's peering"
  value = {
    id                      = module.foundation.vpc_id
    cidr                    = module.foundation.vpc_cidr
    private_route_table_ids = module.foundation.private_route_table_ids
  }
}
