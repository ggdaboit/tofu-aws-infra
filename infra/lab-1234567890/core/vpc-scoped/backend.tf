# IMPORTANT: Remember to update the bucket details to avoid overwriting or replacing the environment state.

terraform {
  backend "s3" {
    bucket       = var.tf_backend_bucket
    key          = "${var.aws_account_id}/core/vpc-scoped/${var.resource_prefix}.tfstate"
    region       = var.aws_region
    use_lockfile = true
    encrypt      = true
  }
}