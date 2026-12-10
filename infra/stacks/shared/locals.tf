locals {
  workload_account_ids = {
    dev = "374222725145"
    prd = "501430758217"
  }

  dns_account_ids = merge(local.workload_account_ids, {
    factory = "418272797740"
  })

  zone = "ssdp.tkpham.com"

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
    id = "ssdp-factory"
  }

  tags = {
    "ManagedBy" = "Terraform",
    "Stack"     = "shared",
    "Repo"      = "."
  }
}

