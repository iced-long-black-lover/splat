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
  }
  required_version = "~> 1.15"

  backend "s3" {
    key    = "workload/ephemeral/terraform.tfstate"
    region = "ap-southeast-2"
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = var.aws_profile_name
}

provider "kubernetes" {
  host = aws_eks_cluster.workload.endpoint

  cluster_ca_certificate = base64decode(aws_eks_cluster.workload.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.workload.name]
  }
}

provider "helm" {
  kubernetes = {
    host = aws_eks_cluster.workload.endpoint

    # To trust kubernetes cluster to enforce TLS
    cluster_ca_certificate = base64decode(aws_eks_cluster.workload.certificate_authority[0].data) # Cluster has private CA generated at creation time

    # For helm to mint token to access kubernetes 
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.workload.name]
    }

  }
}


