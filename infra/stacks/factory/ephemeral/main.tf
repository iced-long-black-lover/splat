# ------------------------------------ Data Sources ------------------------------------ 

data "terraform_remote_state" "persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "factory/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

data "aws_caller_identity" "current" {}

# ------------------------------------ EKS Cluster ------------------------------------ 

# Configure EKS cluster with ArgoCD install 
resource "aws_eks_cluster" "factory" {
  name = "${local.project.id}-factory-default-cluster"

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true # Set "false" and sepcify explicitly the role that has admin permissions in case multiple devs apply this same stack 
  }

  role_arn = local.cluster_role_arn

  vpc_config {
    subnet_ids = local.subnet_ids
  }
}

# Need to additionally allow personal-management to interact with the cluster to do terraform apply 
# resource "aws_eks_access_entry" "admin" {
#   cluster_name  = aws_eks_cluster.factory.name
#   principal_arn = data.aws_caller_identity.current.arn
#   type          = "STANDARD"
# }
# 
# resource "aws_eks_access_policy_association" "admin" {
#   cluster_name  = aws_eks_cluster.factory.name
#   principal_arn = data.aws_caller_identity.current
#   policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
# 
#   access_scope {
#     type = "cluster"
#   }
# 
#   depends_on = [aws_eks_access_entry.admin]
# }

resource "aws_eks_node_group" "factory" {
  cluster_name    = aws_eks_cluster.factory.name
  node_group_name = "${local.project.id}-factory-default-node-group"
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

# ------------------------------------ ArgoCD ------------------------------------ 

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

resource "helm_release" "argocd_root_app" {
  name      = "argocd-root-app"
  chart     = "${path.module}/../../../charts/root-app"
  namespace = "argocd"

  values = [yamlencode({
    repoURL        = local.project.github_url
    targetRevision = "main"
    path           = "gitops"
  })]

  depends_on = [helm_release.argocd]
}

# Store GitHub creds for ArgoCD to watch PRs 
# Use by services that use git clone or anything that needs username and password auth 
resource "kubernetes_secret_v1" "github_pat_basic_auth_format" {
  metadata {
    name      = "github-pat-basic-auth-format"
    namespace = "argocd"
    labels = {
      "argocd.argoproj.io/secret-type" = "repo-creds"
    }
  }

  data = {
    type = "git"
    url  = "https://github.com/iced-long-black-lover"

    # GitHub authenticates on the token alone - any non-empty username works.
    username = "iced-long-black-lover"
    password = var.git_pat
  }

  depends_on = [helm_release.argocd]
}

# Use by services that use github REST APIs 
resource "kubernetes_secret_v1" "github_pat_token_format" {
  metadata {
    name      = "github-pat" # must match tokenRef.secretName in pr-preview.yaml
    namespace = "argocd"
  }

  data = {
    token = var.git_pat # key must match tokenRef.key
  }

  depends_on = [helm_release.argocd]
}


# ------------------------------------ Cluster OIDC Provider ------------------------------------ 

data "tls_certificate" "eks" {
  url = aws_eks_cluster.factory.identity[0].oidc[0].issuer
}

# Create IAM OIDC that points to cluster's OIDC issuer so that STS trusts cluster's signed tokens 
resource "aws_iam_openid_connect_provider" "factory_eks_cluster" {
  url             = aws_eks_cluster.factory.identity[0].oidc[0].issuer
  client_id_list  = ["sts.amazonaws.com"] # STS use OIDC token to mint temp IAM role creds 
  thumbprint_list = [data.tls_certificate.eks.certificates[0].sha1_fingerprint]
}


# ------------------------------------ ExternalDNS ------------------------------------ 

# Configure ExternalDNS app to create DNS records for services 
resource "helm_release" "external_dns" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  namespace        = "argocd"
  create_namespace = true

  depends_on = [aws_eks_node_group.factory]

  values = [yamlencode({
    provider      = { name = "aws" }
    domainFilters = ["tkpham.com"] # only use the hosted zone with this domain
    policy        = "upsert-only"  # prevents ExternalDNS from deleting any existing records
    registry      = "txt"
    txtOwnerId    = "Z00976962HIKMBIBL8734"

    extraArgs = ["--aws-zone-type=public"]
    env = [{
      name  = "AWS_DEFAULT_REGION"
      value = "ap-southeast-2" # EKS is deployed here
    }]
    sources = ["service", "ingress"]
    serviceAccount = {
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.external_dns_irsa.arn
      }
    }
  })]
}

# IAM role assumed by the external-dns pod through IRSA
resource "aws_iam_role" "external_dns_irsa" {
  name               = "external-dns-irsa"
  assume_role_policy = data.aws_iam_policy_document.eks_assume_role.json
}

# Trust policy to allow only irsa from factory cluster to assume 
data "aws_iam_policy_document" "eks_assume_role" {
  statement {
    effect = "Allow"
    principals {
      # Principal is not the pod but the OIDC provider 
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.factory_eks_cluster.arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.factory_eks_cluster.url, "https://", "")}:sub"
      values   = ["system:serviceaccount:argocd:external-dns"] # release namespace : chart SA name
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.factory_eks_cluster.url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "allow_external_dns_updates" {
  name        = "AllowExternalDNSUpdates"
  description = "Allows ExternalDNS to make udpates to Route53 hosted zone"

  policy = jsonencode({
    "Version" = "2012-10-17",
    "Statement" = [
      {
        "Effect" = "Allow",
        "Action" = [
          "route53:ChangeResourceRecordSets",
          "route53:ListResourceRecordSets",
          "route53:ListTagsForResources"
        ],
        "Resource" = ["arn:aws:route53:::hostedzone/Z00976962HIKMBIBL8734"]
      },
      {
        "Effect"   = "Allow",
        "Action"   = ["route53:ListHostedZones"],
        "Resource" = ["*"]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "external_dns_route53" {
  role       = aws_iam_role.external_dns_irsa.name
  policy_arn = aws_iam_policy.allow_external_dns_updates.arn
}
