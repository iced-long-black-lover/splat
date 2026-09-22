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
  region = "ap-southeast-2"
}

