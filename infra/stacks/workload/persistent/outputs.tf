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

output "cluster_node_role_arn" {
  description = "ARN of the EKS cluster node role"
  value       = aws_iam_role.eks_cluster_node.arn
}


output "argocd_cross_account_deploy_role_arn" {
  description = "ARN of IAM role for ArgoCD in AWS Management account to use to deploy cross account"
  value       = aws_iam_role.argocd_cross_account_deploy.arn
}


