locals {
  config = yamldecode(file("${path.module}/../../../platform.yaml"))

  state_backend = {
    bucket  = local.config.state_bucket
    region  = local.config.region
    profile = local.config.accounts.factory.profile
  }
}
