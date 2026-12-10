# ------------------------------------ EKS Cluster ------------------------------------

resource "aws_iam_role" "eks_cluster" {
  name = "${var.name}-cluster-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole",
          "sts:TagSession",
        ]
        Effect = "Allow"
        Principal = {
          Service = "eks.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.eks_cluster.name
}

resource "aws_eks_cluster" "this" {
  name = "${var.name}-default-cluster"

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true # Set to "true" for convenience only, set to "false" to force IAM users to assume the provisioned cluster admin role 
  }

  role_arn = aws_iam_role.eks_cluster.arn

  vpc_config {
    subnet_ids = var.subnet_ids

    endpoint_private_access = var.private_endpoint
    endpoint_public_access  = !var.private_endpoint
    security_group_ids      = var.private_endpoint ? [aws_security_group.api[0].id] : null
  }

  lifecycle {
    precondition {
      condition     = !var.private_endpoint || (var.vpc_id != null && var.vpc_cidr != null)
      error_message = "private_endpoint needs vpc_id and vpc_cidr for the API security group."
    }
  }
}

# Limits the private API endpoint to HTTPS from inside the VPC
resource "aws_security_group" "api" {
  count = var.private_endpoint ? 1 : 0

  name        = "${var.name}-cluster-api"
  description = "HTTPS to the EKS API from inside the VPC"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "api_https" {
  count = var.private_endpoint ? 1 : 0

  security_group_id = aws_security_group.api[0].id
  description       = "HTTPS from the VPC"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = var.vpc_cidr
}

resource "aws_vpc_security_group_ingress_rule" "api_https_allowed" {
  for_each = var.private_endpoint ? toset(var.api_allowed_cidrs) : toset([])

  security_group_id = aws_security_group.api[0].id
  description       = "HTTPS from ${each.value}"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = each.value
}

# ------------------------------------ Worker Nodes ------------------------------------

resource "aws_iam_role" "eks_node" {
  name = "${var.name}-eks-node-role"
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

# Use prefix delegation to extend the number of IPs an ENI of the node can hold, so more pods to be deployed
# from 17 to 110 pods
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "vpc-cni"

  # The addon already exists on a new cluster, so adopt it rather than fail
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  configuration_values = jsonencode({
    enableNetworkPolicy = "true"
    env = {
      ENABLE_PREFIX_DELEGATION = "true"
      WARM_PREFIX_TARGET       = "1" # Keep one spare prefix warm, not a whole ENI
    }
  })
}

# Set max pods
resource "aws_launch_template" "node" {
  name_prefix = "${var.name}-node-"

  # Disk size moves here - a managed node group rejects disk_size once it has a
  # launch template.
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size = var.disk_size
      volume_type = "gp3"
    }
  }

  user_data = base64encode(<<-EOT
    MIME-Version: 1.0
    Content-Type: multipart/mixed; boundary="//"

    --//
    Content-Type: application/node.eks.aws

    apiVersion: node.eks.aws/v1alpha1
    kind: NodeConfig
    spec:
      kubelet:
        config:
          maxPods: 110
    --//--
  EOT
  )
}

resource "aws_eks_node_group" "this" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.name}-default-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  subnet_ids      = var.subnet_ids

  # Avoid race condition with role policy, and let nodes join only once prefix delegation backs 110 pods
  depends_on = [aws_iam_role_policy_attachment.eks_node, aws_eks_addon.vpc_cni]

  instance_types = var.instance_types
  capacity_type  = "ON_DEMAND"
  ami_type       = "AL2023_x86_64_STANDARD"

  launch_template {
    id      = aws_launch_template.node.id
    version = aws_launch_template.node.latest_version
  }

  scaling_config {
    min_size     = var.node_count.min
    max_size     = var.node_count.max
    desired_size = var.node_count.desired
  }
}

# ------------------------------------ Cluster OIDC Provider ------------------------------------

data "tls_certificate" "eks" {
  url = aws_eks_cluster.this.identity[0].oidc[0].issuer
}

# Lets STS trust tokens signed by this cluster, so pods can assume IAM roles (IRSA)
resource "aws_iam_openid_connect_provider" "eks" {
  url             = aws_eks_cluster.this.identity[0].oidc[0].issuer
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
}

# ------------------------------------ Cluster Admin Access ------------------------------------

data "aws_caller_identity" "current" {}

# IAM role with admin access to the cluster
resource "aws_iam_role" "cluster_admin" {
  name = "${var.name}-cluster-admin-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        # Only IAM users of this account, never roles or other accounts
        Condition = {
          ArnLike = {
            "aws:PrincipalArn" = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:user/*"
          }
        }
      }
    ]
  })
}

resource "aws_eks_access_entry" "cluster_admin" {
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_iam_role.cluster_admin.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "cluster_admin" {
  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_iam_role.cluster_admin.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.cluster_admin]
}

# ------------------------------------ ArgoCD Cross-Account Access ------------------------------------

# Role to be used by ArgoCD in management account to perform cross-account deployment
resource "aws_iam_role" "argocd_deploy" {
  count = var.management_account_id != null ? 1 : 0

  name = "${var.name}-argocd-cross-account-deploy-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = [
          "sts:AssumeRole",
        ]
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
          AWS     = "arn:aws:iam::${var.management_account_id}:root"
        }
      }
    ]
  })
}

# Allow the above cross-account deployment role to use K8S API 
resource "aws_eks_access_entry" "argocd_deploy" {
  count = var.management_account_id != null ? 1 : 0

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_iam_role.argocd_deploy[0].arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "argocd_deploy" {
  count = var.management_account_id != null ? 1 : 0

  cluster_name  = aws_eks_cluster.this.name
  principal_arn = aws_iam_role.argocd_deploy[0].arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.argocd_deploy]
}
