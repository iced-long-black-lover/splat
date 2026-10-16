output "connect_command" {
  description = "Opens a shell on the bastion through SSM Session Manager"
  value       = "aws ssm start-session --region ${var.region} --target ${aws_instance.bastion.id}"
}
