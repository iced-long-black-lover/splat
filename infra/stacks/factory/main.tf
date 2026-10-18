# ------------------------------------ Data Sources ------------------------------------ 

data "terraform_remote_state" "shared" {
  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "shared/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# Each workload environment is its own stack under stacks/workload/<env>/
data "terraform_remote_state" "workload" {
  for_each = local.workload_envs

  backend = "s3"

  config = {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/${each.key}/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

# ------------------------------------ Foundation ------------------------------------

module "foundation" {
  source = "../../modules/foundation"

  name = local.project.id
  tags = local.tags
}

# ------------------------------------ EKS Cluster ------------------------------------

module "cluster" {
  source = "../../modules/cluster"

  name             = local.project.id
  cluster_role_arn = local.cluster_role_arn
  subnet_ids       = local.subnet_ids

  node_count = { min = 1, max = 1, desired = 1 }
}

# ------------------------------------ ArgoCD ------------------------------------

module "argocd" {
  source = "../../modules/argocd"

  name              = local.project.id
  oidc_provider_arn = module.cluster.oidc_provider_arn
  oidc_issuer       = module.cluster.oidc_issuer

  gitops_repo_url     = local.project.github_url
  gitops_path         = "gitops/applications" # Only Application manifests, the charts beside it are not raw manifests
  git_credentials_url = "https://github.com/iced-long-black-lover"
  git_username        = "iced-long-black-lover"
  git_pat             = var.git_pat

  managed_clusters = local.workload_clusters

  # The Helm releases need running nodes
  depends_on = [module.cluster]
}

# ------------------------------------ ExternalDNS ------------------------------------ 

# Configure ExternalDNS app to create DNS records for services 
resource "helm_release" "external_dns" {
  name             = "external-dns"
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  namespace        = "argocd"
  create_namespace = true

  depends_on = [module.cluster]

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
      identifiers = [module.cluster.oidc_provider_arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${module.cluster.oidc_issuer}:sub"
      values   = ["system:serviceaccount:argocd:external-dns"] # release namespace : chart SA name
    }

    condition {
      test     = "StringEquals"
      variable = "${module.cluster.oidc_issuer}:aud"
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

  depends_on = [module.cluster]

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

  depends_on = [module.cluster]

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
      identifiers = [module.cluster.oidc_provider_arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${module.cluster.oidc_issuer}:sub"
      values   = ["system:serviceaccount:cert-manager:cert-manager"] # release namespace : chart SA name
    }

    condition {
      test     = "StringEquals"
      variable = "${module.cluster.oidc_issuer}:aud"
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
