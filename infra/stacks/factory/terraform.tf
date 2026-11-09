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
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "factory/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = "personal-management"
}

# The prd account, which accepts the VPC peering and routes back to the factory
provider "aws" {
  alias   = "prd"
  region  = "ap-southeast-2"
  profile = "personal-prd"

  allowed_account_ids = ["501430758217"]
}

provider "kubernetes" {
  host = module.cluster.cluster_endpoint

  cluster_ca_certificate = base64decode(module.cluster.cluster_ca_data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", module.cluster.cluster_name, "--profile", "personal-management"]
  }
}

provider "helm" {
  kubernetes = {
    host = module.cluster.cluster_endpoint

    # To trust kubernetes cluster to enforce TLS
    cluster_ca_certificate = base64decode(module.cluster.cluster_ca_data) # Cluster has private CA generated at creation time

    # For helm to mint token to access kubernetes 
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", module.cluster.cluster_name, "--profile", "personal-management"]
    }

  }
}

provider "tls" {

}

