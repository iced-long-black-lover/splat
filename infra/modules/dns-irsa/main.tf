# AWS identities the DNS add-ons need on a workload cluster. ArgoCD installs the add-ons
# themselves (cert-manager and external-dns) from the GitOps repo, and reads these roles
# from the cluster's ArgoCD registration.

locals {
  # Must match the namespaces and service accounts the add-ons use in the GitOps repo's addons/
  controllers = {
    external_dns = { namespace = "external-dns", name = "external-dns" }
    cert_manager = { namespace = "cert-manager", name = "cert-manager" }
  }
}

# ------------------------------------ Cross-Account DNS ------------------------------------

# Used by the controllers to reach the hosted zone in the factory account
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

resource "aws_iam_policy" "allow_assume_dns" {
  name        = "AllowAssumeFactoryDns"
  description = "Allows workload controllers to assume this environment's DNS role in the factory account"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = var.dns_role_arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "dns_irsa" {
  for_each = local.controllers

  role       = aws_iam_role.dns_irsa[each.key].name
  policy_arn = aws_iam_policy.allow_assume_dns.arn
}
