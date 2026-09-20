output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.factory.name
}

output "cluster_endpoint" {
  description = "EKS API server endpoint. Changes on every rebuild."
  value       = aws_eks_cluster.factory.endpoint
}

# Endpoint and CA are regenerated each time the cluster is recreated, so
# kubeconfig must be refreshed after every `make up`.
output "kubeconfig_command" {
  description = "Run this to point kubectl at the freshly built cluster"
  value       = "aws eks update-kubeconfig --region ap-southeast-2 --name ${aws_eks_cluster.factory.name}"
}
