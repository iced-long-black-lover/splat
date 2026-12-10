output "namespace" {
  description = "Namespace ArgoCD runs in"
  value       = local.namespace
}

output "irsa_role_arn" {
  description = "ARN of the role the ArgoCD controller and server run as"
  value       = aws_iam_role.argocd_irsa.arn
}
