output "controller_role_arn" {
  description = "IAM role for the External Secrets Operator's service account"
  value       = aws_iam_role.controller.arn
}
