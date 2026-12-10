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
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 3.2.1"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4.1"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9.0"
    }
  }
  required_version = "~> 1.15"

  backend "s3" {
    key = "factory/terraform.tfstate"
  }
}

provider "aws" {
  region  = module.config.region
  profile = module.config.accounts.factory.profile

  allowed_account_ids = [module.config.accounts.factory.id]
}

provider "aws" {
  alias   = "prd"
  region  = module.config.region
  profile = module.config.accounts.prd.profile

  allowed_account_ids = [module.config.accounts.prd.id]
}

provider "kubernetes" {
  host = module.cluster.cluster_endpoint

  cluster_ca_certificate = base64decode(module.cluster.cluster_ca_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", module.cluster.cluster_name, "--profile", module.config.accounts.factory.profile]
  }
}

provider "helm" {
  kubernetes = {
    host = module.cluster.cluster_endpoint

    cluster_ca_certificate = base64decode(module.cluster.cluster_ca_data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.cluster.cluster_name, "--profile", module.config.accounts.factory.profile]
    }

  }
}

provider "tls" {

}

