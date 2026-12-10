terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.63.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.4.1"
    }
  }
  required_version = "~> 1.15"

  backend "s3" {
    key = "workload/dev/terraform.tfstate"
  }
}

provider "aws" {
  region  = local.region
  profile = local.profile

  allowed_account_ids = [local.account_id]
}
