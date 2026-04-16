locals {
  global_outputs = data.terraform_remote_state.global.outputs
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