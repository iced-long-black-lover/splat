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
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/prd/ephemeral/terraform.tfstate"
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
