output "vpc_id" {
  description = "ID of the platform VPC"
  value       = aws_vpc.platform.id
}

output "subnet_ids" {
  description = "Platform subnet IDs, one per AZ"
  value       = values(aws_subnet.platform)[*].id
}

output "cluster_role_arn" {
  description = "ARN of the EKS control plane role"
  value       = aws_iam_role.cluster.arn
}

