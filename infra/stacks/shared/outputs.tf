output "ecr_repository_url" {
  description = "Registry URL that CI pushes images to and workloads pull from"
  value       = aws_ecr_repository.artifacts.repository_url
}

output "ecr_repository_arn" {
  description = "ARN of the platform ECR repository"
  value       = aws_ecr_repository.artifacts.arn
}

output "preview_hosted_zone_id" {
  description = "Zone that preview hostnames are created in"
  value       = aws_route53_zone.preview.zone_id
}

output "workload_preview_dns_role_arn" {
  description = "Role workload clusters assume to write records in the preview zone"
  value       = aws_iam_role.workload_preview_dns.arn
}
