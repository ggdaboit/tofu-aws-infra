# Terraform Backend variables

variable "tf_backend_bucket" {
  description = "S3 bucket name used for Terraform backend and remote states."
  type        = string
  default     = ""
}

# General Variables

variable "aws_region" {
  description = "AWS Region."
  type        = string
}

variable "aws_account_id" {
  description = "AWS Account ID."
  type        = string
}

variable "resource_prefix" {
  description = "Resource prefix for EMR AWS Core resources. Needs to be unique per AWS (sub) account."
  type        = string
  default     = null
}

# VPC Variables

variable "vpc_cidr" {
  description = "VPC subnet in CIDR notation."
  type        = string
  default     = ""
}

# Route53 Domain variables

variable "domain_account_id" {
  description = "The AWS account ID that owns the parent hosted zone for the domain."
  type        = string
  default     = "000000000000"
}

variable "domain_account_role_name" {
  description = "The name of the IAM role in the domain account to assume for managing DNS records."
  type        = string
  default     = "route53-domains"
}

variable "domain_name" {
  description = "The root domain name (e.g., 'example.com')."
  type        = string
  default     = "example.com"
}

variable "enable_private_zones" {
  description = "Whether to create private hosted zones associated with a VPC."
  type        = bool
  default     = false
}