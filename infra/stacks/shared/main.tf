# ------------------------------------ IAM Resources ------------------------------------ 

# Role to be assumed by GitHub action to publish image to ECR 

# Configure OIDC token provider trusted by AWS so that we can exchange for STS token later. 
# I've configured this beforehand somewhere so just import it now
data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "github_actions_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github_actions.arn] # Configure OIDC provider is an IAM entity 
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    # Match all repos and their PRs in the org 
    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:iced-long-black-lover@333636200/*:*"]
    }
  }
}

resource "aws_iam_role" "github_actions" {
  name               = "github-actions"
  assume_role_policy = data.aws_iam_policy_document.github_actions_assume_role.json
}

resource "aws_iam_policy" "allow_ecr_access" {
  name        = "AllowGitHubActionsEcrAccess"
  description = "Allows GitHub Actions to push, sign and delete application images in the shared registry"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        # Can't be scoped to a repo 
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken"
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchDeleteImage",
          "ecr:ListImages",
          # Cosign reads the pushed image's manifest to sign it, and stores the signature
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
          "ecr:DescribeImages"
        ]
        Resource = [aws_ecr_repository.artifacts.arn, aws_ecr_repository.backstage.arn]
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "github_actions_ecr" {
  role       = aws_iam_role.github_actions.name
  policy_arn = aws_iam_policy.allow_ecr_access.arn
}


# ------------------------------------ ECR Resources ------------------------------------ 

resource "aws_ecr_repository" "artifacts" {
  name                 = "${local.project.id}-artifacts-registry"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.tags)
}

resource "aws_ecr_repository" "backstage" {
  name                 = "${local.project.id}-backstage"
  image_tag_mutability = "MUTABLE"

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.tags)
}

resource "aws_ecr_repository_policy" "artifacts" {
  repository = aws_ecr_repository.artifacts.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "AllowWorkloadAccountsPull"
        Effect = "Allow"
        Principal = {
          AWS = [for id in values(local.workload_account_ids) : "arn:aws:iam::${id}:root"]
        }
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer",
        ]
      }
    ]
  })
}

# ------------------------------------ DNS ------------------------------------ 

resource "aws_route53_zone" "ssdp" {
  name = local.zone

  # Lets teardown delete the zone while external-dns records are still in it
  force_destroy = true
}

# Set TTL small so that dev's host or router doesn't cache this forever 
resource "aws_route53_record" "ssdp_soa" {
  zone_id = aws_route53_zone.ssdp.zone_id
  name    = aws_route53_zone.ssdp.name
  type    = "SOA"
  ttl     = 60

  allow_overwrite = true

  records = [
    "${aws_route53_zone.ssdp.name_servers[0]}. awsdns-hostmaster.amazon.com. 1 7200 900 1209600 60"
  ]
}

resource "aws_route53_record" "ssdp_delegation" {
  zone_id = "Z00976962HIKMBIBL8734" # tkpham.com
  name    = "ssdp.tkpham.com"
  type    = "NS"
  ttl     = 300
  records = aws_route53_zone.ssdp.name_servers
}

# ------------------------------------ Cross-Account Access ------------------------------------ 

# One role per workload environment, so a cluster can only change its own records
resource "aws_iam_role" "workload_dns" {
  for_each = local.dns_account_ids

  name = "${local.project.id}-workload-${each.key}-dns-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Action    = "sts:AssumeRole"
        Principal = { AWS = "arn:aws:iam::${each.value}:root" }
      }
    ]
  })
}

resource "aws_iam_role_policy" "workload_dns" {
  for_each = local.dns_account_ids

  name = "dns"
  role = aws_iam_role.workload_dns[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = concat([
      {
        # Only the environment's own names, which also covers the DNS-01 challenge records
        Effect   = "Allow"
        Action   = "route53:ChangeResourceRecordSets"
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.ssdp.zone_id}"
        Condition = {
          "ForAllValues:StringLike" = {
            "route53:ChangeResourceRecordSetsNormalizedRecordNames" = local.dns_scopes[each.key].allow
          }
          "ForAllValues:StringEquals" = {
            "route53:ChangeResourceRecordSetsRecordTypes" = ["A", "AAAA", "CNAME", "TXT"]
          }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListResourceRecordSets", "route53:ListTagsForResources"]
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.ssdp.zone_id}"
      },
      {
        # cert-manager polls this while a DNS-01 challenge propagates
        Effect   = "Allow"
        Action   = "route53:GetChange"
        Resource = "arn:aws:route53:::change/*"
      },
      {
        # Account-wide list calls - cannot be resource-scoped
        Effect   = "Allow"
        Action   = ["route53:ListHostedZones", "route53:ListHostedZonesByName"]
        Resource = "*"
      }
      ], length(local.dns_scopes[each.key].deny) == 0 ? [] : [
      {
        # Names under the zone that belong to other environments
        Effect   = "Deny"
        Action   = "route53:ChangeResourceRecordSets"
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.ssdp.zone_id}"
        Condition = {
          "ForAnyValue:StringLike" = {
            "route53:ChangeResourceRecordSetsNormalizedRecordNames" = local.dns_scopes[each.key].deny
          }
        }
      }
    ])
  })
}

