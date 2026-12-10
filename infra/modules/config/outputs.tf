output "region" {
  description = "AWS region of every stack"
  value       = local.config.region
}

output "state_backend" {
  description = "S3 backend settings of the Terraform state, without the key of a stack"
  value       = local.state_backend
}

output "accounts" {
  description = "ID and AWS CLI profile of the factory, dev and prd accounts"
  value = {
    for name in ["factory", "dev", "prd"] : name => {
      id      = local.config.accounts[name].id
      profile = local.config.accounts[name].profile
    }
  }

  precondition {
    condition     = alltrue([for account in values(local.config.accounts) : can(regex("^[0-9]{12}$", account.id))])
    error_message = "Each account id in platform.yaml must be 12 digits, in quotes."
  }
}

output "dns" {
  description = "Platform domain, and the ID of the parent hosted zone that delegates to it"
  value = {
    zone           = local.config.dns.zone
    parent_zone_id = local.config.dns.parent_zone_id
  }
}

output "github" {
  description = "GitHub organization, its numeric ID, and the user who owns the personal access token"
  value = {
    org      = local.config.github.org
    org_id   = local.config.github.org_id
    username = local.config.github.username
  }

  precondition {
    condition     = can(regex("^[0-9]+$", local.config.github.org_id))
    error_message = "github.org_id in platform.yaml must be the numeric ID of the organization, in quotes."
  }
}
