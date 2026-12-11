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

output "argocd_cross_account_deploy_role_arn" {
  description = "ARN of the role ArgoCD in the factory assumes to deploy into this cluster"
  value       = module.cluster.argocd_deploy_role_arn
}

output "kubeconfig_command" {
  description = "Points kubectl at this cluster as the cluster admin role"
  value       = "aws eks update-kubeconfig --region ${local.region} --name ${module.cluster.cluster_name} --role-arn ${module.cluster.cluster_admin_role_arn} --profile ${local.profile}"
}

output "addon_settings" {
  description = "Settings the add-ons need on this cluster"
  value = {
    preview_domain            = "preview.${module.config.dns.zone}"
    dev_domain                = "dev.${module.config.dns.zone}"
    zone_domain               = module.config.dns.zone
    region                    = local.region
    hosted_zone_id            = data.terraform_remote_state.shared.outputs.splat_hosted_zone_id
    dns_role_arn              = data.terraform_remote_state.shared.outputs.workload_dns_role_arns[local.env]
    external_dns_role_arn     = module.dns.external_dns_role_arn
    cert_manager_role_arn     = module.dns.cert_manager_role_arn
    karpenter_role_arn        = module.node_autoscaling.controller_role_arn
    karpenter_queue_name      = module.node_autoscaling.interruption_queue_name
    kyverno_role_arn          = module.policy.admission_controller_role_arn
    external_secrets_role_arn = module.secrets.controller_role_arn
    cluster_name              = module.cluster.cluster_name
    node_role_arn             = module.cluster.node_role_arn
    env                       = local.env

    txt_owner_id = "splat-workload-${local.env}"
  }
}
