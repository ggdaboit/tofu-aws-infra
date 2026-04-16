# Terraform S3 backend configuration

terraform {
  backend "s3" {
    bucket       = var.tf_backend_bucket
    key          = "${var.aws_account_id}/envs/${var.aws_region}/${var.stack_prefix}/${var.resource_prefix}/${var.environment}/${var.product}.tfstate"
    region       = var.aws_region
    use_lockfile = true
    encrypt      = true
  }
}
