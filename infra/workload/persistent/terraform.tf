terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws",
      version = "~> 6.63.0"
    }
  }
  required_version = "~> 1.15"

  # Supply dynamic part at init time 
  backend "s3" {
    # bucket  = "platform-state-${var.aws_account_id}-ap-southeast-2-an"
    key    = "workload/persistent/terraform.tfstate"
    region = "ap-southeast-2"
    # profile = var.aws_profile_name
  }
}

provider "aws" {
  region  = "ap-southeast-2"
  profile = var.aws_profile_name
}
