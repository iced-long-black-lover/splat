# ------------------------------------ Network Resources ------------------------------------

resource "aws_vpc" "this" {
  cidr_block = var.vpc_cidr

  # Both required by EKS so the control plane and nodes can resolve each other
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = var.tags
}

resource "aws_subnet" "public" {
  for_each = var.vpc_public_subnets_cidr_map

  vpc_id                  = aws_vpc.this.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = true

  tags = merge(var.tags, {
    Name                     = "${var.name}-public-${each.key}"
    "kubernetes.io/role/elb" = 1 # Where the AWS controllers place internet-facing load balancers
  })
}

resource "aws_subnet" "private" {
  for_each = var.vpc_private_subnets_cidr_map

  vpc_id            = aws_vpc.this.id
  availability_zone = each.key
  cidr_block        = each.value

  tags = merge(var.tags, {
    Name                              = "${var.name}-private-${each.key}"
    "kubernetes.io/role/internal-elb" = 1 # Where the AWS controllers place internal load balancers
  })
}

# Provision the Internet Gateway separately to make the "public" subnet public
resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
}

resource "aws_route_table_association" "public" {
  for_each = aws_subnet.public

  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

# Elastic IPs for the NAT instances, so egress keeps a stable public IP when an instance is replaced
resource "aws_eip" "nat" {
  for_each = var.vpc_private_subnets_cidr_map
  domain   = "vpc"

  depends_on = [aws_internet_gateway.this]

  tags = merge(var.tags, { Name = "${var.name}-nat-${each.key}" })
}

resource "aws_route_table" "private" {
  for_each = var.vpc_private_subnets_cidr_map

  vpc_id = aws_vpc.this.id

  tags = merge(var.tags, { Name = "${var.name}-private-${each.key}" })
}

# Use this, NAT gateway is too expensive 
module "fck_nat" {
  for_each = var.vpc_private_subnets_cidr_map
  source   = "RaJiska/fck-nat/aws"
  version  = "~> 1.6.1"

  name      = "${var.name}-nat-${each.key}"
  vpc_id    = aws_vpc.this.id
  subnet_id = aws_subnet.public[each.key].id

  eip_allocation_ids = [aws_eip.nat[each.key].allocation_id]

  update_route_tables = true
  route_tables_ids = {
    private = aws_route_table.private[each.key].id
  }

  tags = var.tags
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
}

data "aws_region" "current" {}

resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.this.id
  service_name      = "com.amazonaws.${data.aws_region.current.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = concat([aws_route_table.public.id], [for rt in aws_route_table.private : rt.id])

  tags = merge(var.tags, { Name = "${var.name}-s3" })
}

# ------------------------------------ EKS Cluster Role ------------------------------------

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
