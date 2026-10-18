# Everything a workload cluster needs to serve PR previews at https://pr-<n>.<domain>:
# ingress-nginx, a wildcard certificate from cert-manager, and external-dns writing
# records into the preview zone in the factory account.

locals {
  controllers = {
    external_dns = { namespace = "external-dns", name = "external-dns" }
    cert_manager = { namespace = "cert-manager", name = "cert-manager" }
  }

  cert_issuer_chart         = "${path.module}/../../../gitops/charts/cert-issuer"
  preview_certificate_chart = "${path.module}/../../../gitops/charts/preview-certificate"
}

# ------------------------------------ Cross-Account DNS ------------------------------------

# Used by the controllers to reach the preview hosted zone in the factory account
resource "aws_iam_role" "dns_irsa" {
  for_each = local.controllers

  name               = "${var.name}-${each.value.name}-irsa"
  assume_role_policy = data.aws_iam_policy_document.dns_irsa_assume_role[each.key].json
}

data "aws_iam_policy_document" "dns_irsa_assume_role" {
  for_each = local.controllers

  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_issuer}:sub"
      values   = ["system:serviceaccount:${each.value.namespace}:${each.value.name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_issuer}:aud"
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
        Resource = var.preview_dns_role_arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "dns_irsa" {
  for_each = local.controllers

  role       = aws_iam_role.dns_irsa[each.key].name
  policy_arn = aws_iam_policy.allow_assume_preview_dns.arn
}

# ------------------------------------ Ingress Controller ------------------------------------

resource "helm_release" "ingress_nginx" {
  name             = "ingress-controller"
  repository       = "https://kubernetes.github.io/ingress-nginx"
  chart            = "ingress-nginx"
  namespace        = "ingress-nginx"
  create_namespace = true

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
  name             = local.controllers.cert_manager.name
  repository       = "https://charts.jetstack.io"
  chart            = "cert-manager"
  namespace        = local.controllers.cert_manager.namespace
  version          = "v1.21.2"
  create_namespace = true

  values = [yamlencode({
    crds = {
      enabled = true
    }

    startupapicheck = {
      enabled = false
    }

    serviceAccount = {
      name = local.controllers.cert_manager.name
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.dns_irsa["cert_manager"].arn
      }
    }
  })]
}

resource "helm_release" "cert_issuer" {
  name      = "cert-issuer"
  chart     = local.cert_issuer_chart
  namespace = local.controllers.cert_manager.namespace

  depends_on = [helm_release.cert_manager]

  # helm_release diffs its arguments, not the contents of a local chart
  set = [{
    name  = "chartChecksum"
    value = sha1(join("", [for f in fileset(local.cert_issuer_chart, "**") : filesha1("${local.cert_issuer_chart}/${f}")]))
  }]

  values = [yamlencode({
    hostedZoneID = var.preview_hosted_zone_id

    # IRSA has given cert-manager an identity here.
    role = var.preview_dns_role_arn
  })]
}

# Wildcard certificate ingress-nginx serves as its default for every preview host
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
  name             = local.controllers.external_dns.name
  repository       = "https://kubernetes-sigs.github.io/external-dns/"
  chart            = "external-dns"
  namespace        = local.controllers.external_dns.namespace
  create_namespace = true

  values = [yamlencode({
    provider      = { name = "aws" }
    domainFilters = [var.preview_domain]
    policy        = "sync"
    registry      = "txt"

    # Must differ from every other external-dns writing to this zone, or two
    # instances will treat each other's records as unowned.
    txtOwnerId = var.txt_owner_id

    # The zone is in the factory account; IRSA identifies this pod here, then
    # the flag assumes the role that may write there.
    extraArgs = [
      "--aws-assume-role=${var.preview_dns_role_arn}",
      "--aws-zone-type=public",
    ]

    env = [{
      name  = "AWS_DEFAULT_REGION"
      value = var.region
    }]

    sources = ["service", "ingress"]

    serviceAccount = {
      name = local.controllers.external_dns.name
      annotations = {
        "eks.amazonaws.com/role-arn" = aws_iam_role.dns_irsa["external_dns"].arn
      }
    }
  })]
}
