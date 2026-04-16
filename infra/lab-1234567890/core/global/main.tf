module "core" {
  # Prefer pinning to a tag/commit.
  source = "git::https://github.com/ggdaboit/tofu-aws-core-infra.git?ref=main"

  context = "global"

  # General
  aws_region      = var.aws_region
  aws_account_id  = var.aws_account_id
  resource_prefix = var.resource_prefix

  # IAM
  create_iam_role_eventbridge_scheduler   = true
  create_iam_role_rds_enhanced_monitoring = true
  create_iam_role_rds_s3_integration      = true
}