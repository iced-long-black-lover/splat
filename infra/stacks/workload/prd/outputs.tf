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
