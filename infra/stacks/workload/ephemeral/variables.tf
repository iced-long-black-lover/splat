locals {
  env = terraform.workspace

  envs = {
    dev = { account_id = "374222725145", profile = "personal-dev" }
    # qas = { account_id = "", profile = "personal-qas" }
    # prd = { account_id = "501430758217", profile = "personal-prd" }
  }

  profile = local.envs[local.env].profile

  preview_dns_controllers = {
    external_dns = {
      namespace = "external-dns"
      name      = "external-dns"
    }
    cert_manager = {
      namespace = "cert-manager"
      name      = "cert-manager"
    }
  }

  factory_preview_dns_role_arn = data.terraform_remote_state.factory_persistent.outputs.workload_preview_dns_role_arn
  preview_hosted_zone_id       = data.terraform_remote_state.factory_persistent.outputs.preview_hosted_zone_id

  cert_issuer_chart         = "${path.module}/../../../charts/cert-issuer"
  preview_certificate_chart = "${path.module}/../../../charts/preview-certificate"

  vpc_id           = data.terraform_remote_state.persistent.outputs.vpc_id
  subnet_ids       = data.terraform_remote_state.persistent.outputs.subnet_ids
  cluster_role_arn = data.terraform_remote_state.persistent.outputs.cluster_role_arn


  argocd_cross_account_deploy_role_arn = data.terraform_remote_state.persistent.outputs.argocd_cross_account_deploy_role_arn

  project = {
    id = "ssdp-workload"
  }
}
