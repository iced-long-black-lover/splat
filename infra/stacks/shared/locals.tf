locals {
  workload_account_ids = {
    dev = module.config.accounts.dev.id
    prd = module.config.accounts.prd.id
  }

  dns_account_ids = merge(local.workload_account_ids, {
    factory = module.config.accounts.factory.id
  })

  zone = module.config.dns.zone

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

  project = {
    id = "splat-factory"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "shared",
    "Repo"      = "."
  }
}

