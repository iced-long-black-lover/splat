locals {
  namespace = "argocd"
}

# ------------------------------------ ArgoCD ------------------------------------

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  namespace        = local.namespace
  create_namespace = true

  set = [{
    name  = "server.service.type"
    value = "LoadBalancer"
  }]

  values = [yamlencode({
    configs = {
      params = {
        "applicationsetcontroller.enable.new.git.file.globbing" = true
      }
    }
    controller = {
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.argocd_irsa.arn
        }
      }
    }
    server = {
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.argocd_irsa.arn
        }
      }
    }
  })]
}

resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  namespace  = local.namespace

  values = [yamlencode({
    applications = {
      platform = {
        namespace = local.namespace
        project   = "default"

        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = var.gitops_path
          directory      = { recurse = true, exclude = "{charts/*,envs/*,environments/*}" }
        }

        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.namespace
        }

        syncPolicy = {
          automated = {
            prune    = true
            selfHeal = true
          }
          syncOptions = ["CreateNamespace=true"]
        }
      }
    }
  })]

  depends_on = [helm_release.argocd]
}

resource "kubernetes_secret_v1" "github_pat_basic_auth_format" {
  metadata {
    name      = "github-pat-basic-auth-format"
    namespace = local.namespace
    labels = {
      "argocd.argoproj.io/secret-type" = "repo-creds"
    }
  }

  data = {
    type     = "git"
    url      = var.git_credentials_url
    username = var.git_username
    password = var.git_pat
  }

  depends_on = [helm_release.argocd]
}

resource "kubernetes_secret_v1" "github_pat_token_format" {
  metadata {
    name      = "github-pat"
    namespace = local.namespace
  }

  data = {
    token = var.git_pat
  }

  depends_on = [helm_release.argocd]
}

# ------------------------------------ IRSA ------------------------------------

resource "aws_iam_role" "argocd_irsa" {
  name               = "${var.name}-argocd-irsa"
  assume_role_policy = data.aws_iam_policy_document.argocd_assume_role.json
}

data "aws_iam_policy_document" "argocd_assume_role" {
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
      values = [
        "system:serviceaccount:${local.namespace}:argocd-application-controller",
        "system:serviceaccount:${local.namespace}:argocd-server",
      ]
    }

    condition {
      test     = "StringEquals"
      variable = "${var.oidc_issuer}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

# ------------------------------------ Managed Clusters ------------------------------------

resource "aws_iam_policy" "allow_argocd_cross_account_deploy" {
  count = length(var.managed_clusters) > 0 ? 1 : 0

  name        = "${var.name}-AllowArgoCDCrossAccountDeploy"
  description = "Allows ArgoCD to assume the deploy role of each cluster it manages"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "sts:AssumeRole"
        Resource = [for c in values(var.managed_clusters) : c.deploy_role_arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "argocd_cross_account_deploy" {
  count = length(var.managed_clusters) > 0 ? 1 : 0

  role       = aws_iam_role.argocd_irsa.name
  policy_arn = aws_iam_policy.allow_argocd_cross_account_deploy[0].arn
}

resource "kubernetes_secret_v1" "managed_cluster" {
  for_each = var.managed_clusters

  metadata {
    name        = each.key
    namespace   = local.namespace
    annotations = each.value.annotations
    labels = merge(each.value.labels, {
      "argocd.argoproj.io/secret-type" = "cluster"
    })
  }

  data = {
    name   = each.key
    server = each.value.endpoint

    config = jsonencode({
      awsAuthConfig = {
        clusterName = each.value.cluster_name
        roleARN     = each.value.deploy_role_arn
      }
      tlsClientConfig = {
        insecure = false
        caData   = each.value.ca_data
      }
    })
  }

  depends_on = [helm_release.argocd]
}

resource "kubernetes_secret_v1" "self_cluster" {
  metadata {
    name        = var.self_cluster.name
    namespace   = local.namespace
    annotations = var.self_cluster.annotations
    labels = merge(var.self_cluster.labels, {
      "argocd.argoproj.io/secret-type" = "cluster"
    })
  }

  data = {
    name   = var.self_cluster.name
    server = "https://kubernetes.default.svc"
    config = jsonencode({ tlsClientConfig = { insecure = false } })
  }

  depends_on = [helm_release.argocd]
}
