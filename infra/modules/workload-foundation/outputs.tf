output "vpc_id" {
  description = "ID of the workload VPC"
  value       = aws_vpc.this.id
}

output "subnet_ids" {
  description = "Workload subnet IDs, one per AZ"
  value       = values(aws_subnet.public)[*].id
}

output "cluster_role_arn" {
  description = "ARN of the EKS control plane role"
  value       = aws_iam_role.eks_cluster.arn
}

output "argocd_cross_account_deploy_role_arn" {
  description = "ARN of the role ArgoCD in the factory assumes to deploy into this account"
  value       = aws_iam_role.argocd_deploy.arn
}
