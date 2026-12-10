output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = module.cluster.cluster_name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint. Changes on every rebuild."
  value       = module.cluster.cluster_endpoint
}

# Endpoint and CA are regenerated each time the cluster is recreated, so
# kubeconfig must be refreshed after every `make up`.
output "kubeconfig_command" {
  description = "Run this to point kubectl at the freshly built cluster"
  value       = "aws eks update-kubeconfig --region ap-southeast-2 --name ${module.cluster.cluster_name}"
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
