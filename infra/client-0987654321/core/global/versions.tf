terraform {
  required_version = "~> 1.11"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.34"
    }

    external = {
      source  = "hashicorp/external"
      version = "~> 2.3.5"
    }
  }
}