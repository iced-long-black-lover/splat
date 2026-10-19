output "external_dns_role_arn" {
  description = "Role the external-dns service account runs as through IRSA"
  value       = aws_iam_role.dns_irsa["external_dns"].arn
}

output "cert_manager_role_arn" {
  description = "Role the cert-manager service account runs as through IRSA"
  value       = aws_iam_role.dns_irsa["cert_manager"].arn
}
