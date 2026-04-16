module "core" {
  source = "git::https://github.com/ggdaboit/tofu-aws-core-infra.git?ref=main"

  context = "regional"

  # General
  aws_region      = var.aws_region
  aws_account_id  = var.aws_account_id
  resource_prefix = var.resource_prefix

  # IAM roles are created by the global context and passed into the regional context
  iam_role_rds_enhanced_monitoring_arn = local.global_outputs.core.iam_roles.rds_enhanced_monitoring.arn
  iam_role_rds_s3_integration_arn      = local.global_outputs.core.iam_roles.rds_s3_integration.arn

  # Notifications
  create_sns_topic             = true
  sns_topic_subscription_email = "notifications@example.com"

  # Enable built-in KMS alerts (adds default EventBridge rule+target)
  enable_kms_disabled_alert = true
  enable_kms_deletion_alert = true

  # VPC
  create_vpc         = true
  enable_nat_gateway = true
  single_nat_gateway = true
  create_igw         = true
  vpc_cidr           = var.vpc_cidr

  # SSM Jumpbox
  create_ssm_jumpbox = true
}

module "route53_domain" {
  source = "git::https://github.com/ggdaboit/tofu-aws-modules.git//modules/route53-domain?ref=main"

  domain_name          = var.domain_name
  public_subdomains    = [var.resource_prefix]
  enable_private_zones = var.enable_private_zones
  vpc_id               = module.core.vpc_id

  providers = {
    aws                      = aws
    aws.network_route53_role = aws.network_route53_role
  }

  depends_on = [module.core]
}