# Terraform Backend variables

variable "tf_backend_bucket" {
  description = "S3 bucket name used for Terraform backend and remote states."
  type        = string
  default     = ""
}

# General variables

variable "aws_region" {
  description = "AWS Region where resources will be provisioned."
  type        = string

  validation {
    condition     = length(trimspace(var.aws_region)) > 0
    error_message = "aws_region must be a non-empty string."
  }
}

variable "aws_account_id" {
  description = "AWS Account ID for resource provisioning."
  type        = string

  validation {
    condition     = length(trimspace(var.aws_account_id)) > 0
    error_message = "aws_account_id must be a non-empty string."
  }
}

variable "resource_prefix" {
  description = "Short prefix that uniquely identifies this workload/tenant within the stack. Used in state key organization and to prefix workload resources."
  type        = string

  validation {
    condition     = length(var.resource_prefix) <= 15
    error_message = "The resource_prefix value must be at most 15 characters long."
  }

  validation {
    condition     = length(trimspace(var.resource_prefix)) > 0
    error_message = "resource_prefix must be a non-empty string."
  }
}

variable "product" {
  description = "Product name to be deployed."
  type        = string

  validation {
    condition     = length(trimspace(var.product)) > 0
    error_message = "product must be a non-empty string."
  }
}

variable "environment" {
  description = "Environment to be deployed (e.g., prod, test, homol). Must be at most 8 characters."
  type        = string

  validation {
    condition     = length(var.environment) <= 8
    error_message = "The environment value must be at most 8 characters long."
  }

  validation {
    condition     = length(trimspace(var.environment)) > 0
    error_message = "environment must be a non-empty string."
  }
}

