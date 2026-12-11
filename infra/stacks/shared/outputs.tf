output "ecr_repository_url" {
  description = "Registry URL that CI pushes images to and workloads pull from"
  value       = aws_ecr_repository.artifacts.repository_url
}

output "ecr_repository_arn" {
  description = "ARN of the platform ECR repository"
  value       = aws_ecr_repository.artifacts.arn
}

output "backstage_repository_url" {
  description = "Registry URL the Backstage repo's CI pushes the Backstage image to"
  value       = aws_ecr_repository.backstage.repository_url
}

output "splat_hosted_zone_id" {
  description = "Zone that preview and dev hostnames are created in"
  value       = aws_route53_zone.splat.zone_id
}

output "workload_dns_role_arns" {
  description = "Role each workload environment assumes to change its own records in the zone"
  value       = { for env, role in aws_iam_role.workload_dns : env => role.arn }
}
