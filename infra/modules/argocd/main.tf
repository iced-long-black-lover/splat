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
        # Lets pr-preview's **/ssdp.yaml find ssdp.yaml in any folder, including the repo root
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
    # Set this up so ArgoCD can show stuff from managed clusters
    server = {
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.argocd_irsa.arn
        }
      }
    }
  })]
}

# App-of-apps root, the single Application that syncs everything under the GitOps path
resource "helm_release" "argocd_apps" {
  name       = "argocd-apps"
  repository = "https://argoproj.github.io/argo-helm"
  chart      = "argocd-apps"
  namespace  = local.namespace

  values = [yamlencode({
    applications = {
      platform = {
        namespace = local.namespace
        project   = "default" # Restrict to logical grouped project if needed

        source = {
          repoURL        = var.gitops_repo_url
          targetRevision = var.gitops_revision
          path           = var.gitops_path
          # Recursively syncs. charts/ holds Helm charts, envs/ holds Helm values Kargo writes and
          # environments/ holds add-on Helm values, none of which are manifests to apply directly.
          directory = { recurse = true, exclude = "{charts/*,envs/*,environments/*}" }
        }

        destination = {
          server    = "https://kubernetes.default.svc"
          namespace = local.namespace
        }

        syncPolicy = {
          automated = {
            prune    = true # Delete objects that disappear from the manifests
            selfHeal = true # Revert manual edits made directly in the cluster
          }
          syncOptions = ["CreateNamespace=true"]
        }
      }
    }
  })]

  # The Application CRD comes with ArgoCD
  depends_on = [helm_release.argocd]
}

# Store GitHub creds for ArgoCD to watch PRs
# Use by services that use git clone or anything that needs username and password auth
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

# Use by services that use github REST APIs
resource "kubernetes_secret_v1" "github_pat_token_format" {
  metadata {
    name      = "github-pat" # must match tokenRef.secretName in pr-preview.yaml
    namespace = local.namespace
  }

  data = {
    token = var.git_pat # key must match tokenRef.key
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

# ArgoCD IRSA needs to assume a role in each managed cluster's account to interact with it.
# Skipped when ArgoCD only manages the cluster it runs in, since a policy needs at least one resource.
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

# Registers each managed cluster with ArgoCD, mint access token through AWS CLI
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
    # ArgoCD requires a unique cluster name, which the map key provides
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

# Registers the cluster ArgoCD runs in with labels and annotations, so ApplicationSets can match it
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
