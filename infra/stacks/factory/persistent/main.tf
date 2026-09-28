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

# ------------------------------------ ECR Resources ------------------------------------ 

resource "aws_ecr_repository" "artifacts" {
  name                 = "${local.project.id}-artifacts-registry"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.tags)
}

resource "aws_ecr_repository_policy" "artifacts" {
  repository = aws_ecr_repository.artifacts.name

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

# ------------------------------------ DNS ------------------------------------ 

# A dedicated zone for preview hostnames
resource "aws_route53_zone" "preview" {
  name = "preview.tkpham.com"
}

# Set TTL small so that dev's host or router doesn't cache this forever 
resource "aws_route53_record" "preview_soa" {
  zone_id = aws_route53_zone.preview.zone_id
  name    = aws_route53_zone.preview.name
  type    = "SOA"
  ttl     = 60

  allow_overwrite = true

  records = [
    "${aws_route53_zone.preview.name_servers[0]}. awsdns-hostmaster.amazon.com. 1 7200 900 1209600 60"
  ]
}

resource "aws_route53_record" "preview_delegation" {
  zone_id = "Z00976962HIKMBIBL8734" # tkpham.com
  name    = "preview.tkpham.com"
  type    = "NS"
  ttl     = 300
  records = aws_route53_zone.preview.name_servers
}
