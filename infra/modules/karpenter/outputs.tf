output "controller_role_arn" {
  description = "IAM role of the Karpenter controller. Put it on the service account through the eks.amazonaws.com/role-arn annotation."
  value       = aws_iam_role.karpenter.arn
}

output "interruption_queue_name" {
  description = "Name of the SQS queue that receives interruption events. Set it as the chart's settings.interruptionQueue."
  value       = aws_sqs_queue.interruption.name
}
