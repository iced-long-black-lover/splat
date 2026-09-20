# Configure EKS cluster with ArgoCD install 
resource "aws_eks_cluster" "factory" {
  name = "factory-cluster"

  # Config IAM access to the cluster 
  access_config {
    authentication_mode = "API"
  }

  # K8s control plan use this role to act on your behalf 
  # Role and its policy attachment are owned by the persistent stack
  role_arn = local.cluster_role_arn

  vpc_config {
    # Required to spread resources to at least 2 different AZs for HA 
    subnet_ids = local.subnet_ids
  }
}
