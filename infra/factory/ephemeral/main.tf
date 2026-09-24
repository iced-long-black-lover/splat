# ------------------------------------ K8s Resources ------------------------------------ 

# Configure EKS cluster with ArgoCD install 
resource "aws_eks_cluster" "factory" {
  name = "${local.project.id}-factory-default-cluster"

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true # Set "false" and sepcify explicitly the role that has admin permissions in case multiple devs apply this same stack 
  }

  role_arn = local.cluster_role_arn

  vpc_config {
    subnet_ids = local.subnet_ids
  }
}

# Need to additionally allow personal-management to interact with the cluster to do terraform apply 
# resource "aws_eks_access_entry" "admin" {
#   cluster_name  = aws_eks_cluster.factory.name
#   principal_arn = data.aws_caller_identity.current.arn
#   type          = "STANDARD"
# }
# 
# resource "aws_eks_access_policy_association" "admin" {
#   cluster_name  = aws_eks_cluster.factory.name
#   principal_arn = data.aws_caller_identity.current
#   policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
# 
#   access_scope {
#     type = "cluster"
#   }
# 
#   depends_on = [aws_eks_access_entry.admin]
# }

resource "aws_eks_node_group" "factory" {
  cluster_name    = aws_eks_cluster.factory.name
  node_group_name = "${local.project.id}-factory-default-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  depends_on      = [aws_iam_role_policy_attachment.eks_node_policy] # Avoid race condition with role policy 
  subnet_ids      = local.subnet_ids

  instance_types = ["t3.medium"]
  capacity_type  = "ON_DEMAND"
  ami_type       = "AL2023_x86_64_STANDARD"
  disk_size      = 20

  //! Always use one node, we are poor
  scaling_config {
    max_size     = 1
    min_size     = 1
    desired_size = 1
  }
}

# Instance of a chart deployed to k8s cluster 
resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm" # Repo that stores the chart 
  chart            = "argo-cd"                              # Path to the chart
  namespace        = "argocd"
  create_namespace = true

  set = [{
    name  = "server.service.type"
    value = "LoadBalancer"
  }]

  depends_on = [aws_eks_node_group.factory] # Always create explicit deps 
}

variable "git_pat" {
  description = "This is the github PAT used by ArgoCD to pull changes from default repo"
  type        = string
  sensitive   = true
}

# Stores repo secrets in K8s and label it correctly so ArgoCD can scan  
resource "kubernetes_secret_v1" "default_repo" {
  metadata {
    name      = "default-repo"
    namespace = "argocd"
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    type     = "git"
    url      = "https://github.com/kaydenpham27/self-service-aws-developer-platform-test-app.git"
    username = "kaydenpham27"
    password = var.git_pat
  }

  depends_on = [helm_release.argocd] # Use argocd namespace created by helm release
}

# ------------------------------------ IAM Resources ------------------------------------ 

resource "aws_iam_role" "eks_node" {
  name = "${local.project.id}-eks-node-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eks_node_policy" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  ])
  role       = aws_iam_role.eks_node.name
  policy_arn = each.value
}




