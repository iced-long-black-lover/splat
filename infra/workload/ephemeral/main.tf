# ------------------------------------ K8s Resources ------------------------------------ 

resource "aws_eks_cluster" "workload" {
  name = "${local.project.id}-workload-default-cluster"

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true # Set "false" and sepcify explicitly the role that has admin permissions in case multiple devs apply this same stack 
  }

  role_arn = local.cluster_role_arn

  vpc_config {
    subnet_ids = local.subnet_ids
  }
}

resource "aws_eks_node_group" "workload" {
  cluster_name    = aws_eks_cluster.workload.name
  node_group_name = "${local.project.id}-workload-default-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  depends_on      = [aws_iam_role_policy_attachment.eks_node] # Avoid race condition with role policy 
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

# Need to additionally allow personal-management to interact with the cluster to do terraform apply 
resource "aws_eks_access_entry" "argocd_cross_account_deploy" {
  cluster_name  = aws_eks_cluster.workload.name
  principal_arn = local.argocd_cross_account_deploy_role_arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "argocd_cross_account_deploy" {
  cluster_name  = aws_eks_cluster.workload.name
  principal_arn = data.aws_caller_identity.current.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.argocd_cross_account_deploy]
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

resource "aws_iam_role_policy_attachment" "eks_node" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  ])
  role       = aws_iam_role.eks_node.name
  policy_arn = each.value
}


