locals {
  workload_account_ids = {
    dev = "374222725145"
    prd = "501430758217"
  }

  dns_account_ids = merge(local.workload_account_ids, {
    factory = "418272797740"
  })

  zone = "ssdp.tkpham.com"

  # Record names each workload environment may change in the zone. prd owns the apex
  # wildcard, minus the names under it that belong to dev and previews.
  dns_scopes = {
    dev = {
      allow = ["*.preview.${local.zone}", "*.dev.${local.zone}"]
      deny  = []
    }
    prd = {
      allow = ["*.${local.zone}"]
      deny  = ["preview.${local.zone}", "*.preview.${local.zone}", "dev.${local.zone}", "*.dev.${local.zone}", "platform.${local.zone}", "*.platform.${local.zone}"]
    }
    factory = {
      allow = ["*.platform.${local.zone}"]
      deny  = []
    }
  }

  # Shared resources live in the factory account. Keeping the factory prefix keeps
  # the ECR repository name that app repos store in their CI variables.
  project = {
    id = "ssdp-factory"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "shared",
    "Repo"      = "."
  }
}


