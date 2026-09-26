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
  }
  required_version = "~> 1.15"

  backend "s3" {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "factory/ephemeral/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = "personal-management"
}

provider "kubernetes" {
  host = aws_eks_cluster.factory.endpoint

  cluster_ca_certificate = base64decode(aws_eks_cluster.factory.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.factory.name, "--profile", "personal-management"]
  }
}

provider "helm" {
  kubernetes = {
    host = aws_eks_cluster.factory.endpoint

    # To trust kubernetes cluster to enforce TLS
    cluster_ca_certificate = base64decode(aws_eks_cluster.factory.certificate_authority[0].data) # Cluster has private CA generated at creation time

    # For helm to mint token to access kubernetes 
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.factory.name, "--profile", "personal-management"]
    }

  }
}

provider "tls" {

}

