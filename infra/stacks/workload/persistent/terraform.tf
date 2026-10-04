terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws",
      version = "~> 6.63.0"
    }
  }
  required_version = "~> 1.15"

  # Use workspace for different envs so we use fixed object key here 
  backend "s3" {
    bucket  = "platform-state-418272797740-ap-southeast-2-an"
    key     = "workload/persistent/terraform.tfstate"
    region  = "ap-southeast-2"
    profile = "personal-management"
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = local.profile
}
