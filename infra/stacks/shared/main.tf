# ------------------------------------ Config ------------------------------------

module "config" {
  source = "../../modules/config"
}

# ------------------------------------ IAM Resources ------------------------------------ 

data "aws_iam_openid_connect_provider" "github_actions" {
  url = "https://token.actions.githubusercontent.com"
}

data "aws_iam_policy_document" "github_actions_assume_role" {
  statement {
    effect = "Allow"
    principals {
      type        = "Federated"
      identifiers = [data.aws_iam_openid_connect_provider.github_actions.arn]
    }
    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringLike"
      variable = "token.actions.githubusercontent.com:sub"
      values   = ["repo:${module.config.github.org}@${module.config.github.org_id}/*:*"]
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
  force_delete         = true

  image_scanning_configuration {
    scan_on_push = true
  }

  tags = merge(local.tags)
}

resource "aws_ecr_repository" "backstage" {
  name                 = "${local.project.id}-backstage"
  image_tag_mutability = "MUTABLE"
  force_delete         = true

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

resource "aws_route53_zone" "splat" {
  name = local.zone

  force_destroy = true
}

resource "aws_route53_record" "splat_soa" {
  zone_id = aws_route53_zone.splat.zone_id
  name    = aws_route53_zone.splat.name
  type    = "SOA"
  ttl     = 60

  allow_overwrite = true

  records = [
    "${aws_route53_zone.splat.name_servers[0]}. awsdns-hostmaster.amazon.com. 1 7200 900 1209600 60"
  ]
}

resource "aws_route53_record" "splat_delegation" {
  zone_id = module.config.dns.parent_zone_id
  name    = local.zone
  type    = "NS"
  ttl     = 300
  records = aws_route53_zone.splat.name_servers
}

# ------------------------------------ Cross-Account Access ------------------------------------ 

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
        Effect   = "Allow"
        Action   = "route53:ChangeResourceRecordSets"
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.splat.zone_id}"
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
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.splat.zone_id}"
      },
      {
        Effect   = "Allow"
        Action   = "route53:GetChange"
        Resource = "arn:aws:route53:::change/*"
      },
      {
        Effect   = "Allow"
        Action   = ["route53:ListHostedZones", "route53:ListHostedZonesByName"]
        Resource = "*"
      }
      ], length(local.dns_scopes[each.key].deny) == 0 ? [] : [
      {
        Effect   = "Deny"
        Action   = "route53:ChangeResourceRecordSets"
        Resource = "arn:aws:route53:::hostedzone/${aws_route53_zone.splat.zone_id}"
        Condition = {
          "ForAnyValue:StringLike" = {
            "route53:ChangeResourceRecordSetsNormalizedRecordNames" = local.dns_scopes[each.key].deny
          }
        }
      }
    ])
  })
}

