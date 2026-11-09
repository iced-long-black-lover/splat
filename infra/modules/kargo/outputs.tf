output "admin_password" {
  description = "Password of the Kargo admin account"
  value       = random_password.admin.result
  sensitive   = true
}

output "controller_role_arn" {
  description = "The IAM role that the Kargo controller uses. The factory stack puts this role in an annotation on the factory cluster registration in ArgoCD."
  value       = aws_iam_role.controller.arn
}
