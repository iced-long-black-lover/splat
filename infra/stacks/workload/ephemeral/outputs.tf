output "cluster_name" {
  description = "Name of the workload EKS cluster"
  value       = aws_eks_cluster.workload.name
}

output "cluster_endpoint" {
  description = "API server endpoint ArgoCD connects to"
  value       = aws_eks_cluster.workload.endpoint
}

output "cluster_ca_data" {
  description = "Base64 CA bundle that authenticates the API server"
  value       = aws_eks_cluster.workload.certificate_authority[0].data
}
