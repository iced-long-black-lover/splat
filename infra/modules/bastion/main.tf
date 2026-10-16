# Bastion host to connect from local host to k8s cluster's private network.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# ------------------------------------ IAM ------------------------------------

resource "aws_iam_role" "bastion" {
  name = "${var.name}-bastion-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action    = "sts:AssumeRole"
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
      }
    ]
  })
}

# Lets SSM Session Manager reach the instance
resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.bastion.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# Lets the bastion build a kubeconfig for the cluster
resource "aws_iam_role_policy" "describe_cluster" {
  name = "DescribeCluster"
  role = aws_iam_role.bastion.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "eks:DescribeCluster"
        Resource = var.cluster_arn
      }
    ]
  })
}

resource "aws_iam_instance_profile" "bastion" {
  name = "${var.name}-bastion"
  role = aws_iam_role.bastion.name
}

# ------------------------------------ Cluster Access ------------------------------------

resource "aws_eks_access_entry" "bastion" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.bastion.arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "bastion" {
  cluster_name  = var.cluster_name
  principal_arn = aws_iam_role.bastion.arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.bastion]
}

# ------------------------------------ Instance ------------------------------------

resource "aws_security_group" "bastion" {
  name        = "${var.name}-bastion"
  description = "Bastion host - outbound only"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "bastion_all" {
  security_group_id = aws_security_group.bastion.id
  description       = "SSM, the EKS API and package downloads"
  ip_protocol       = "-1" # All protocol 
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_instance" "bastion" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  iam_instance_profile   = aws_iam_instance_profile.bastion.name
  vpc_security_group_ids = [aws_security_group.bastion.id]

  metadata_options {
    http_tokens = "required" # IMDSv2 only
  }

  root_block_device {
    encrypted = true
  }

  # Installs kubectl matching the cluster version and a shared kubeconfig for it
  user_data_replace_on_change = true
  user_data                   = <<-EOT
    #!/bin/bash
    set -euo pipefail

    version=$(curl -fsSL https://dl.k8s.io/release/stable-${var.cluster_version}.txt)
    curl -fsSLo /usr/local/lib/kubectl "https://dl.k8s.io/release/$${version}/bin/linux/amd64/kubectl"
    chmod +x /usr/local/lib/kubectl

    aws eks update-kubeconfig --region ${var.region} --name ${var.cluster_name} --kubeconfig /etc/kubeconfig
    chmod 644 /etc/kubeconfig

    # Session Manager shells skip login profiles, so point kubectl at the kubeconfig directly
    cat > /usr/local/bin/kubectl <<'WRAPPER'
    #!/bin/sh
    export KUBECONFIG="$${KUBECONFIG:-/etc/kubeconfig}"
    exec /usr/local/lib/kubectl "$@"
    WRAPPER
    chmod +x /usr/local/bin/kubectl
  EOT

  tags = { Name = "${var.name}-bastion" }

  # The access entry must exist before anyone uses kubectl from here
  depends_on = [aws_eks_access_policy_association.bastion]
}
