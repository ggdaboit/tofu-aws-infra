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

variable "platform_prefix" {
  description = "Resource prefix for EMR AWS Platform resources. Needs to be unique per AWS (sub) account."
  type        = string
  default     = null
}

variable "resource_prefix" {
  description = "Resource prefix for EMR AWS Core resources. Needs to be unique per AWS (sub) account."
  type        = string
  default     = null
}