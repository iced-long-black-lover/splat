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

# ------------------------------------ Git credentials ------------------------------------

# Kargo looks up credentials in each Project's namespace, then in this shared one, so every
# generated Project can use them. The chart is told not to create it, since Terraform must.
resource "kubernetes_namespace_v1" "shared_resources" {
  metadata {
    name = "kargo-shared-resources"
  }
}

resource "kubernetes_secret_v1" "github" {
  metadata {
    name      = "github"
    namespace = kubernetes_namespace_v1.shared_resources.metadata[0].name
    labels = {
      "kargo.akuity.io/cred-type" = "git"
    }
  }

  data = {
    repoURL        = "${var.git_credentials_url}/.*"
    repoURLIsRegex = "true"
    username       = var.git_username
    password       = var.git_pat
  }
}

# ------------------------------------ Controller IRSA ------------------------------------

# Lets the Kargo controller discover new images in ECR. All Projects share this one role, so
# there are no per-Project roles. Kargo always tries to assume kargo-project-<project> first.
# This role has no sts:AssumeRole permission, so AWS denies that, and Kargo uses this role.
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
