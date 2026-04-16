locals {
  global_outputs   = data.terraform_remote_state.global.outputs
  regional_outputs = data.terraform_remote_state.regional.outputs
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