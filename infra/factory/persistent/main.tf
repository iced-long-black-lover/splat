locals {
  platform_subnets = {
    "ap-southeast-2a" = "10.0.0.0/24"
    "ap-southeast-2b" = "10.0.1.0/24"
  }
}

resource "aws_vpc" "platform" {
  cidr_block = "10.0.0.0/16"

  # Both required by EKS so the control plane and nodes can resolve each other
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "platform"
  }
}

# One subnet per AZ - EKS requires at least 2 AZs for HA
resource "aws_subnet" "platform" {
  for_each = local.platform_subnets

  vpc_id            = aws_vpc.platform.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = {
    Name = "platform-${each.key}"
  }
}

resource "aws_iam_role_policy_attachment" "cluster-policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
  role       = aws_iam_role.cluster.name
}

resource "aws_iam_role" "cluster" {
  name = "factory-cluster-role"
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
  name                 = "platform"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = {
    Name = "platform"
  }
}
