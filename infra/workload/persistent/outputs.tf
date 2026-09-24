output "vpc_id" {
  description = "ID of the platform VPC"
  value       = aws_vpc.platform.id
}

output "subnet_ids" {
  description = "Platform subnet IDs, one per AZ"
  value       = values(aws_subnet.public)[*].id
}

output "cluster_role_arn" {
  description = "ARN of the EKS control plane role"
  value       = aws_iam_role.eks_cluster.arn
}

output "cross_account_argocd_deploy_role_arn" {
  description = "ARN of IAM role for ArgoCD in AWS Management account to use to deploy cross account"
  value       = aws_iam_role.cross_account_deploy.arn
}


