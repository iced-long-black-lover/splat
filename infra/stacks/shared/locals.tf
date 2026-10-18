locals {
  workload_account_ids = {
    dev = "374222725145"
    prd = "501430758217"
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


