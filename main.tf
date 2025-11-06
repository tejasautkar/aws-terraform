# main.tf
terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  backend "local" {}
}

# Configure AWS provider
provider "aws" {
  region = "ap-south-1"  # Change if needed
}

