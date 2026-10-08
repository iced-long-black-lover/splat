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

# Each workload environment is its own stack under stacks/workload/<env>/
data "terraform_remote_state" "workload_ephemeral" {
  for_each = local.workload_envs

  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/${each.key}/ephemeral/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

data "terraform_remote_state" "workload_persistent" {
  for_each = local.workload_envs

  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/${each.key}/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ EKS Cluster ------------------------------------ 

# Configure EKS cluster with ArgoCD install 
resource "aws_eks_cluster" "factory" {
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

# Use prefix delegation to extend the number of IPs an ENI of the node can hold, so more pods to be deployed
# from 17 to 110 pods
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.factory.name
  addon_name   = "vpc-cni"

  # The addon already exists on a new cluster, so adopt it rather than fail
  resolve_conflicts_on_create = "OVERWRITE"
  resolve_conflicts_on_update = "OVERWRITE"

  configuration_values = jsonencode({
    env = {
      ENABLE_PREFIX_DELEGATION = "true"
      WARM_PREFIX_TARGET       = "1" # Keep one spare prefix warm, not a whole ENI
    }
  })
}

# Set max pods 
resource "aws_launch_template" "factory_node" {
  name_prefix = "${local.project.id}-node-"

  # Disk size moves here - a managed node group rejects disk_size once it has a
  # launch template.
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size = 20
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

resource "aws_eks_node_group" "factory" {
  cluster_name    = aws_eks_cluster.factory.name
  node_group_name = "${local.project.id}-default-node-group"
  node_role_arn   = aws_iam_role.eks_node.arn
  depends_on      = [aws_iam_role_policy_attachment.eks_node] # Avoid race condition with role policy 
  subnet_ids      = local.subnet_ids

  instance_types = ["t3.medium"]
  capacity_type  = "ON_DEMAND"
  ami_type       = "AL2023_x86_64_STANDARD"

  launch_template {
    id      = aws_launch_template.factory_node.id
    version = aws_launch_template.factory_node.latest_version
  }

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

  values = [yamlencode({
    controller = {
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.argocd_irsa.arn
        }
      }
    }
    # Set this up so ArgoCD can show stuff from workload cluster 
    server = {
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.argocd_irsa.arn
        }
      }
    }
  })]

  depends_on = [aws_eks_node_group.factory] # Always create explicit deps 
}

resource "helm_release" "argocd_root_app" {
  name      = "argocd-root-app"
  chart     = local.root_app_chart
  namespace = "argocd"

  set = [{
    name  = "chartChecksum"
    value = sha1(join("", [for f in fileset(local.root_app_chart, "**") : filesha1("${local.root_app_chart}/${f}")]))
  }]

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
    domainFilters = ["preview.tkpham.com"] # dedicated zone, delegated from the apex

    # sync lets records be deleted when a PR closes. Safe only because the zone
    # above contains nothing but preview hostnames.
    policy     = "sync"
    registry   = "txt"
    txtOwnerId = local.previewHostedZoneID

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
        "Resource" = ["arn:aws:route53:::hostedzone/${local.previewHostedZoneID}"]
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

# ------------------------------------ Nginx Ingress Controller ----------------------------------- 

resource "helm_release" "ingress_nginx" {
  name             = "ingress-controller"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  namespace        = "ingress-nginx"
  create_namespace = true

  depends_on = [aws_eks_node_group.factory]

  # One wildcard record on the shared ingress load balancer covers every
  # preview host, so no per-PR record has to be created or cleaned up.
  values = [yamlencode({
    controller = {
      service = {
        annotations = {
          "external-dns.alpha.kubernetes.io/hostname" = "*.preview.tkpham.com"
        }
      }

      extraArgs = {
        default-ssl-certificate = "ingress-nginx/preview-wildcard-tls"
      }

      config = {
        force-ssl-redirect = "true"
      }
    }
  })]
}

# ------------------------------------ Cert Manager -----------------------------------

# Certification manager to directly manager TLS terminations and issues certs 
resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  namespace        = "cert-manager"
  version          = "v1.21.2"
  create_namespace = true

  depends_on = [aws_eks_node_group.factory]

  values = [yamlencode({
    # Certificate, Issuer and ClusterIssuer are CRDs, we need these 
    crds = {
      enabled = true
    }

    serviceAccount = {
      annotations = {
        "eks.amazonaws.com/role-arn" : aws_iam_role.cert_manager_irsa.arn
      }
    }
  })]
}

# IAM role assumed by the cert-manager pod through IRSA
resource "aws_iam_role" "cert_manager_irsa" {
  name               = "cert-manager-irsa"
  assume_role_policy = data.aws_iam_policy_document.eks_cert_manager_assume_role.json
}

data "aws_iam_policy_document" "eks_cert_manager_assume_role" {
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
      values   = ["system:serviceaccount:cert-manager:cert-manager"] # release namespace : chart SA name
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.factory_eks_cluster.url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_policy" "allow_cert_manager_route_53" {
  name        = "AllowCertManagerRoute53"
  description = "Allows Cert Manager to add records to Route53 to solve the DNS01 challenge"

  policy = jsonencode({
    "Version" = "2012-10-17",
    "Statement" = [
      {
        "Effect" : "Allow",
        "Action" : "route53:GetChange",
        "Resource" : "arn:aws:route53:::change/*"
      },
      {
        "Effect" : "Allow",
        "Action" : [
          "route53:ChangeResourceRecordSets",
          "route53:ListResourceRecordSets"
        ],
        "Resource" : "arn:aws:route53:::hostedzone/${local.previewHostedZoneID}",
        "Condition" : {
          "ForAllValues:StringEquals" : {
            "route53:ChangeResourceRecordSetsRecordTypes" : ["TXT"]
          }
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "cert_manager_route53" {
  role       = aws_iam_role.cert_manager_irsa.name
  policy_arn = aws_iam_policy.allow_cert_manager_route_53.arn
}

# Issuer represents the CAs, is needed to response to cert signing requests from the Certification manager
resource "helm_release" "cert_issuer" {
  name      = "cert-issuer"
  chart     = local.cert_issuer_chart
  namespace = "cert-manager"

  depends_on = [helm_release.cert_manager]

  # Need this to trigger update when editted
  set = [{
    name  = "chartChecksum"
    value = sha1(join("", [for f in fileset(local.cert_issuer_chart, "**") : filesha1("${local.cert_issuer_chart}/${f}")]))
  }]

  values = [yamlencode({
    hostedZoneID = local.previewHostedZoneID
  })]
}

# ------------------------------------ Workload Cluster ------------------------------------ 

resource "aws_iam_role" "argocd_irsa" {
  name               = "argocd-irsa"
  assume_role_policy = data.aws_iam_policy_document.argocd_assume_role.json
}

data "aws_iam_policy_document" "argocd_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.factory_eks_cluster.arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.factory_eks_cluster.url, "https://", "")}:sub"
      values = [
        "system:serviceaccount:argocd:argocd-application-controller",
        "system:serviceaccount:argocd:argocd-server",
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(aws_iam_openid_connect_provider.factory_eks_cluster.url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

# ArgoCD IRSA needs to assume a role in workload account to interact with its cluster 
resource "aws_iam_policy" "allow_argocd_cross_account_deploy" {
  name        = "AllowArgoCDCrossAccountDeploy"
  description = "Allows ArgoCD in the factory to assume the deploy role in workload accounts"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = values(local.argocd_cross_account_deploy_role_arns)
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "argocd_cross_account_deploy" {
  role       = aws_iam_role.argocd_irsa.name
  policy_arn = aws_iam_policy.allow_argocd_cross_account_deploy.arn
}

# Registers the workload cluster with ArgoCD, mint access token through AWS CLI 
resource "kubernetes_secret_v1" "workload_cluster" {
  for_each = local.workload_clusters

  metadata {
    name      = "workload-cluster-${each.key}"
    namespace = "argocd"
    labels = {
      "argocd.argoproj.io/secret-type" = "cluster"
    }
  }

  data = {
    # ArgoCD requires a unique cluster name, and the EKS cluster names are
    # identical across workload accounts - so the environment names it.
    name   = "workload-cluster-${each.key}"
    server = each.value.endpoint

    config = jsonencode({
      awsAuthConfig = {
        clusterName = each.value.name
        roleARN     = local.argocd_cross_account_deploy_role_arns[each.key]
      }
      tlsClientConfig = {
        insecure = false
        caData   = each.value.ca_data
      }
    })
  }

  depends_on = [helm_release.argocd]
}
