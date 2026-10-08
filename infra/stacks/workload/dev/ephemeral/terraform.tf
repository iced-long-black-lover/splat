terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.63.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.3.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4.1"
    }
  }
  required_version = "~> 1.15"

  backend "s3" {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/dev/ephemeral/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

provider "aws" {
  region  = local.region
  profile = local.profile

  # Refuse to run if the profile resolves to any other account
  allowed_account_ids = [local.account_id]
}

provider "helm" {
  kubernetes = {
    host = module.cluster.cluster_endpoint

    cluster_ca_certificate = base64decode(module.cluster.cluster_ca_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.cluster.cluster_name, "--profile", local.profile]
    }
  }
}
