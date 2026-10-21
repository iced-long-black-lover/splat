locals {
  namespace = "kargo"
}

# ------------------------------------ Admin account ------------------------------------

resource "kubernetes_namespace_v1" "kargo" {
  metadata {
    name = local.namespace
  }
}

resource "random_password" "admin" {
  length  = 32
  special = false
}

resource "random_password" "token_signing_key" {
  length  = 32
  special = false
}

# Read by the Kargo chart through api.secret.name
resource "kubernetes_secret_v1" "api" {
  metadata {
    name      = "kargo-api"
    namespace = kubernetes_namespace_v1.kargo.metadata[0].name
  }

  data = {
    ADMIN_ACCOUNT_PASSWORD_HASH     = random_password.admin.bcrypt_hash
    ADMIN_ACCOUNT_TOKEN_SIGNING_KEY = random_password.token_signing_key.result
  }
}

# ------------------------------------ Controller IRSA ------------------------------------

# Lets the Kargo controller discover new images in ECR. Kargo first tries a per-Project role
# named kargo-project-<project>, then falls back to this one, so Projects need no Terraform.
resource "aws_iam_role" "controller" {
  name               = "${var.name}-kargo-controller"
  assume_role_policy = data.aws_iam_policy_document.controller_assume_role.json
}

data "aws_iam_policy_document" "controller_assume_role" {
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
      values   = ["system:serviceaccount:${local.namespace}:kargo-controller"]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role_policy" "controller_ecr_read" {
  name = "ecr-read"
  role = aws_iam_role.controller.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchGetImage",
          "ecr:DescribeImages",
          "ecr:GetDownloadUrlForLayer",
          "ecr:ListImages",
        ]
        Resource = var.ecr_repository_arn
      }
    ]
  })
}
