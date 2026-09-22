locals {
  project = {
    id = "self-service-developer-platform"
  }
}

# Configure EKS cluster with ArgoCD install 
resource "aws_eks_cluster" "factory" {
  name = "${local.project.id}-factory-default-cluster"

  access_config {
    authentication_mode = "API"
  }

  role_arn = local.cluster_role_arn

  vpc_config {
    subnet_ids = local.subnet_ids
  }
}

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
    "arn:aws:iam::aws:policy/ AmazonEC2ContainerRegistryReadOnly"
  ])
  role       = aws_iam_role.eks_node.name
  policy_arn = each.value
}

resource "aws_eks_node_group" "factory" {
  cluster_name    = aws_eks_cluster.factory.name
  node_group_name = "${local.project.id}-factory-default-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  subnet_ids      = local.subnet_ids

  instance_types = ["t3.medium"]
  capacity_type  = "SPOT"
  ami_type       = "AL2023_x86_64_STANDARD"
  disk_size      = 20

  //! Always use one node, we are poor
  scaling_config {
    max_size     = 1
    min_size     = 1
    desired_size = 1
  }
}

# Configure helm binary to talk to our cluster 
provider "helm" {
  kubernetes = {
    host = aws_eks_cluster.factory.endpoint

    # To trust kubernetes cluster to enforce TLS
    cluster_ca_certificate = base64decode(aws_eks_cluster.factory.certificate_authority[0].data) # Cluster has private CA generated at creation time

    # For helm to mint token to access kubernetes 
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.factory.name]
    }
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



