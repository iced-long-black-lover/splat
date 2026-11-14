output "cluster_name" {
  description = "Name of the EKS cluster"
  value       = aws_eks_cluster.this.name
}

output "cluster_endpoint" {
  description = "API server endpoint"
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_ca_data" {
  description = "Base64 CA bundle that authenticates the API server"
  value       = aws_eks_cluster.this.certificate_authority[0].data
}

output "oidc_provider_arn" {
  description = "IAM OIDC provider of the cluster, the principal of IRSA trust policies"
  value       = aws_iam_openid_connect_provider.eks.arn
}

output "oidc_issuer" {
  description = "OIDC issuer host without the scheme, the prefix of IRSA condition keys"
  value       = replace(aws_iam_openid_connect_provider.eks.url, "https://", "")
}

output "cluster_arn" {
  description = "ARN of the EKS cluster"
  value       = aws_eks_cluster.this.arn
}

output "cluster_version" {
  description = "Kubernetes minor version of the cluster, e.g. 1.33"
  value       = aws_eks_cluster.this.version
}

output "argocd_deploy_role_arn" {
  description = "ARN of the role ArgoCD in the factory assumes to deploy into this cluster, null without management_account_id"
  value       = one(aws_iam_role.argocd_deploy[*].arn)
}

output "cluster_admin_role_arn" {
  description = "ARN of the role to assume for cluster admin access"
  value       = aws_iam_role.cluster_admin.arn
}

output "node_role_arn" {
  description = "IAM role of the cluster's nodes. Karpenter gives it to the nodes it launches, so they join through the same access entry."
  value       = aws_iam_role.eks_node.arn
}
