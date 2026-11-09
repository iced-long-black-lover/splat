output "vpc_id" {
  description = "ID of the workload VPC"
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per AZ"
  value       = values(aws_subnet.public)[*].id
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per AZ"
  value       = values(aws_subnet.private)[*].id
}

output "cluster_role_arn" {
  description = "ARN of the EKS control plane role"
  value       = aws_iam_role.eks_cluster.arn
}

output "vpc_cidr" {
  description = "CIDR block of the VPC"
  value       = aws_vpc.this.cidr_block
}

output "private_route_table_ids" {
  description = "Route tables of the private subnets, one per AZ, for routes to peered VPCs"
  value       = values(aws_route_table.private)[*].id
}
