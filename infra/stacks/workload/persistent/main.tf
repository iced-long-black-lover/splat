# ------------------------------------ Network Resources ------------------------------------  

resource "aws_vpc" "platform" {
  cidr_block = "10.0.0.0/16"

  # Both required by EKS so the control plane and nodes can resolve each other
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = local.tags
}

# One subnet per AZ - EKS requires at least 2 AZs for HA
resource "aws_subnet" "public" {
  for_each = local.platform_subnets

  vpc_id                  = aws_vpc.platform.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = true # For nodes to talk to the Internet

  tags = merge(local.tags, {
    Name                     = "${local.project.id}-subnet-${each.key}"
    "kubernetes.io/role/elb" = 1 # AWS controller finds this to provision public load balancers, need this to expose ArgoCD publicly 
  })
}

# Internet Gateway is needed for worker nodes to talk to control plane (K8S Cluster API managed by AWS)
resource "aws_internet_gateway" "platform" {
  vpc_id = aws_vpc.platform.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.platform.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.platform.id
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ------------------------------------ IAM Resources ------------------------------------ 

resource "aws_iam_role_policy_attachment" "eks_cluster" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.eks_cluster.name
}

resource "aws_iam_role" "eks_cluster" {
  name = "${local.project.id}-cluster-role"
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

resource "aws_iam_role_policy_attachment" "eks_cluster_node_ecr" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  role       = aws_iam_role.eks_cluster_node.name
}

resource "aws_iam_role" "eks_cluster_node" {
  name = "${local.project.id}-cluster-node-role"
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
        }
      }
    ]
  })
}


# Role to be used by ArgoCD in management account to perform cross-account deployment 
resource "aws_iam_role" "argocd_cross_account_deploy" {
  name = "${local.project.id}-argocd-cross-account-deploy-role"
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
          AWS     = "arn:aws:iam::${local.management_account_id}:root"
        }
      }
    ]
  })
}


