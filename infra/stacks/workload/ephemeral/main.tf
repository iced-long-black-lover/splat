# ------------------------------------ Data Sources ------------------------------------ 

data "terraform_remote_state" "persistent" {
  backend = "s3"

  # Without this the read falls back to the default workspace's state
  workspace = terraform.workspace

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

data "aws_caller_identity" "current" {}

data "terraform_remote_state" "factory_persistent" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "factory/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ K8s Resources ------------------------------------

resource "aws_eks_cluster" "workload" {
  name = "${local.project.id}-default-cluster"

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
  node_group_name = "${local.project.id}-default-node-group"
  node_role_arn   = aws_iam_role.workload_eks_node.arn
  depends_on      = [aws_iam_role_policy_attachment.workload_eks_node] # Avoid race condition with role policy 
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

resource "aws_eks_access_entry" "workload_argocd_deploy" {
  cluster_name  = aws_eks_cluster.workload.name
  principal_arn = local.argocd_cross_account_deploy_role_arn
  type          = "STANDARD"
}

resource "aws_eks_access_policy_association" "workload_argocd_deploy" {
  cluster_name  = aws_eks_cluster.workload.name
  principal_arn = local.argocd_cross_account_deploy_role_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }

  depends_on = [aws_eks_access_entry.workload_argocd_deploy]
}

# ------------------------------------ IAM Resources ------------------------------------ 

resource "aws_iam_role" "workload_eks_node" {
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

resource "aws_iam_role_policy_attachment" "workload_eks_node" {
  for_each = toset([
    "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy",
    "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy",
    "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  ])
  role       = aws_iam_role.workload_eks_node.name
  policy_arn = each.value
}




# ------------------------------------ Cluster OIDC Provider ------------------------------------ 

data "tls_certificate" "workload_eks" {
  url = aws_eks_cluster.workload.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "workload_eks" {
  url             = aws_eks_cluster.workload.identity[0].oidc[0].issuer
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.workload_eks.certificates[0].sha1_fingerprint]
}

# ------------------------------------ Cross-Account DNS ------------------------------------ 

# This role is used by workload cluster controllers to interact with factory preview hosted zone in factory
resource "aws_iam_role" "workload_preview_dns_irsa" {
  for_each = local.preview_dns_controllers

  name               = "${local.project.id}-${each.value.name}-irsa"
  assume_role_policy = data.aws_iam_policy_document.workload_preview_dns_assume_role[each.key].json
}

data "aws_iam_policy_document" "workload_preview_dns_assume_role" {
  for_each = local.preview_dns_controllers

  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.workload_eks.arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.workload_eks.url, "https://", "")}:sub"
      values   = ["system:serviceaccount:${each.value.namespace}:${each.value.name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.workload_eks.url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "allow_assume_preview_dns" {
  name        = "AllowAssumeFactoryPreviewDns"
  description = "Allows workload controllers to assume the preview DNS role in the factory account"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = local.factory_preview_dns_role_arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "workload_preview_dns_irsa" {
  for_each = local.preview_dns_controllers

  role       = aws_iam_role.workload_preview_dns_irsa[each.key].name
  policy_arn = aws_iam_policy.allow_assume_preview_dns.arn
}

# ------------------------------------ Ingress Controller ------------------------------------ 

resource "helm_release" "ingress_nginx" {
  name             = "ingress-controller"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  namespace        = "ingress-nginx"
  create_namespace = true

  depends_on = [aws_eks_node_group.workload]

  values = [yamlencode({
    controller = {
      extraArgs = {
        default-ssl-certificate = "ingress-nginx/preview-wildcard-tls"
      }

      config = {
        force-ssl-redirect = "true"
      }
    }
  })]
}

# ------------------------------------ Cert Manager ------------------------------------ 

resource "helm_release" "cert_manager" {
  name             = local.preview_dns_controllers.cert_manager.name
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  namespace        = local.preview_dns_controllers.cert_manager.namespace
  version          = "v1.21.2"
  create_namespace = true

  depends_on = [aws_eks_node_group.workload]

  values = [yamlencode({
    crds = {
      enabled = true
    }

    startupapicheck = {
      enabled = false
    }

    serviceAccount = {
      name = local.preview_dns_controllers.cert_manager.name
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.workload_preview_dns_irsa["cert_manager"].arn
      }
    }
  })]
}

resource "helm_release" "cert_issuer" {
  name      = "cert-issuer"
  chart     = local.cert_issuer_chart
  namespace = local.preview_dns_controllers.cert_manager.namespace

  depends_on = [helm_release.cert_manager]

  # helm_release diffs its arguments, not the contents of a local chart
  set = [{
    name  = "chartChecksum"
    value = sha1(join("", [for f in fileset(local.cert_issuer_chart, "**") : filesha1("${local.cert_issuer_chart}/${f}")]))
  }]

  values = [yamlencode({
    hostedZoneID = local.preview_hosted_zone_id

    # IRSA has given cert-manager an identity here.
    role = local.factory_preview_dns_role_arn
  })]
}

resource "helm_release" "preview_certificate" {
  name      = "preview-certificate"
  chart     = local.preview_certificate_chart
  namespace = helm_release.ingress_nginx.namespace

  depends_on = [helm_release.cert_issuer]

  set = [{
    name  = "chartChecksum"
    value = sha1(join("", [for f in fileset(local.preview_certificate_chart, "**") : filesha1("${local.preview_certificate_chart}/${f}")]))
  }]
}

# ------------------------------------ ExternalDNS ------------------------------------ 

resource "helm_release" "external_dns" {
  name             = local.preview_dns_controllers.external_dns.name
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  namespace        = local.preview_dns_controllers.external_dns.namespace
  create_namespace = true

  depends_on = [aws_eks_node_group.workload]

  values = [yamlencode({
    provider      = { name = "aws" }
    domainFilters = ["preview.tkpham.com"]
    policy        = "sync"
    registry      = "txt"

    # Must differ from every other external-dns writing to this zone, or two
    # instances will treat each other's records as unowned.
    txtOwnerId = "ssdp-workload-${local.env}"

    # The zone is in the factory account; IRSA identifies this pod here, then
    # the flag assumes the role that may write there.
    extraArgs = [
      "--aws-assume-role=${local.factory_preview_dns_role_arn}",
      "--aws-zone-type=public",
    ]

    env = [{
      name  = "AWS_DEFAULT_REGION"
      value = "ap-southeast-2"
    }]

    sources = ["service", "ingress"]

    serviceAccount = {
      name = local.preview_dns_controllers.external_dns.name
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.workload_preview_dns_irsa["external_dns"].arn
      }
    }
  })]
}

