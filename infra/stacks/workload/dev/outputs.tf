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
