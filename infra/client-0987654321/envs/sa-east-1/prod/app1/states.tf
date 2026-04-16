locals {
  regional_outputs   = data.terraform_remote_state.regional.outputs
  global_outputs     = data.terraform_remote_state.global.outputs
  vpc_scoped_outputs = data.terraform_remote_state.vpc_scoped.outputs
}

data "terraform_remote_state" "global" {
  backend = "s3"
  config = {
    bucket       = var.tf_backend_bucket
    key          = "${var.aws_account_id}/core/global/global.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  }
}

data "terraform_remote_state" "regional" {
  backend = "s3"
  config = {
    bucket       = var.tf_backend_bucket
    key          = "${var.aws_account_id}/core/regional/${var.aws_region}.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  }
}

data "terraform_remote_state" "vpc_scoped" {
  backend = "s3"
  config = {
    bucket       = var.tf_backend_bucket
    key          = "${var.aws_account_id}/core/vpc-scoped/${var.resource_prefix}.tfstate"
    region       = "${var.aws_region}"
    encrypt      = true
    use_lockfile = true
  }
}