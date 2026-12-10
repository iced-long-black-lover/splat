output "admission_controller_role_arn" {
  description = "IAM role for the Kyverno admission controller's service account"
  value       = aws_iam_role.admission_controller.arn
}
