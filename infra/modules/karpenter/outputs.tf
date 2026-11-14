output "controller_role_arn" {
  description = "IAM role of the Karpenter controller. Put it on the service account through the eks.amazonaws.com/role-arn annotation."
  value       = aws_iam_role.karpenter.arn
}
