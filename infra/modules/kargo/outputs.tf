output "admin_password" {
  description = "Password of the Kargo admin account"
  value       = random_password.admin.result
  sensitive   = true
}

output "controller_role_arn" {
  description = "Role the Kargo controller runs as. Must match controller.serviceAccount.iamRole in the GitOps repo."
  value       = aws_iam_role.controller.arn
}
