terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "5.66.0"
    }
    archive = {
      source  = "hashicorp/archive"
      version = "2.5.0"
    }
    local = {
      source  = "hashicorp/local"
      version = "2.5.2"
    }
  }

  backend "s3" {
    bucket         = "animals4life-tf-remote-state"
    region         = "us-east-1"
    key            = "tfstate"
    encrypt        = true
    dynamodb_table = "animals4life-tf-state"
  }
}

# Default provider, used by every module that isn't given an explicit one.
provider "aws" {
  region = var.aws_region
}

provider "aws" {
  alias  = "us-east-1"
  region = "us-east-1"
}

provider "local" {}
