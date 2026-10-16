output "vpc_id" {
  description = "ID of the workload VPC"
  value       = module.foundation.vpc_id
}

output "subnet_ids" {
  description = "Workload subnet IDs, one per AZ"
  value       = module.foundation.subnet_ids
}

output "cluster_role_arn" {
  description = "ARN of the EKS control plane role"
  value       = module.foundation.cluster_role_arn
}

output "argocd_cross_account_deploy_role_arn" {
  description = "ARN of the role ArgoCD in the factory assumes to deploy into this account"
  value       = module.foundation.argocd_cross_account_deploy_role_arn
}

output "vpc_cidr" {
  description = "CIDR block of the workload VPC, allowed to reach the private cluster API"
  value       = module.foundation.vpc_cidr
}
