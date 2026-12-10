terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws",
      version = "~> 6.63.0"
    }
  }
  required_version = "~> 1.15"

  backend "s3" {
    key = "shared/terraform.tfstate"
  }
}

provider "aws" {
  region  = module.config.region
  profile = module.config.accounts.factory.profile

  allowed_account_ids = [module.config.accounts.factory.id]
}
