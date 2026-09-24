locals {
  workload_account_ids = {
    dev = "374222725145"
    prd = "501430758217"
  }

  platform_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }

  project = {
    id = "self-service-developer-platform"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "factory/persistent",
    "Repo"      = "."
  }
}


# ------------------------------------ Network Resources ------------------------------------  

resource "aws_vpc" "platform" {
  cidr_block = "10.0.0.0/16"

  # Both required by EKS so the control plane and nodes can resolve each other
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = local.tags
}

# One subnet per AZ - EKS requires at least 2 AZs for HA
resource "aws_subnet" "platform" {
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
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.platform.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.platform.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.platform

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# ------------------------------------ IAM Resources ------------------------------------ 

resource "aws_iam_role_policy_attachment" "cluster-policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.cluster.name
}

resource "aws_iam_role" "cluster" {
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

resource "aws_ecr_repository" "platform" {
  name                 = "${local.project.id}-artifacts-registry"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.tags)
}

resource "aws_ecr_repository_policy" "platform" {
  repository = aws_ecr_repository.platform.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowWorkloadAccountsPull"
        Effect = "Allow"
        Principal = {
          AWS = [for id in values(local.workload_account_ids) : "arn:aws:iam::${id}:root"]
        }
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
        ]
      }
    ]
  })
}
