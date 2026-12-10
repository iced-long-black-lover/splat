output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.cluster.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint. Changes on every rebuild."
  value       = module.cluster.cluster_endpoint
}

output "kubeconfig_command" {
  description = "Run this to point kubectl at the freshly built cluster"
  value       = "aws eks update-kubeconfig --region ${module.config.region} --name ${module.cluster.cluster_name}"
}

output "kargo_admin_password" {
  description = "Password of the Kargo admin account"
  value       = module.promotion.admin_password
  sensitive   = true
}

output "kargo_controller_role_arn" {
  description = "Role the Kargo controller runs as"
  value       = module.promotion.controller_role_arn
}
