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

# Elastic IPs for NAT gateways 
resource "aws_eip" "nat" {
  for_each = var.vpc_private_subnets_cidr_map
  domain   = "vpc"

  depends_on = [aws_internet_gateway.this]

  tags = merge(var.tags, { Name = "${var.name}-nat-${each.key}" })
}

# Allows nodes in private subnets to access the Internet 
# TODO: We can use a cheap instance here to cut the cost 
resource "aws_nat_gateway" "this" {
  for_each = var.vpc_private_subnets_cidr_map

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id
  depends_on    = [aws_internet_gateway.this]

  tags = merge(var.tags, { Name = "${var.name}-nat-${each.key}" })
}

# Configure the NAT gateway to proxy private subnet traffic to the Internet 
resource "aws_route_table" "private" {
  for_each = var.vpc_private_subnets_cidr_map

  vpc_id = aws_vpc.this.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.this[each.key].id
  }

  tags = merge(var.tags, { Name = "${var.name}-private-${each.key}" })
}

resource "aws_route_table_association" "private" {
  for_each = aws_subnet.private

  subnet_id      = each.value.id
  route_table_id = aws_route_table.private[each.key].id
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
