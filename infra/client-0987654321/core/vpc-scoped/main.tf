module "core" {
  source = "git::https://github.com/ggdaboit/tofu-aws-core-infra.git?ref=main"

  context = "vpc-scoped"

  # General    
  aws_region      = var.aws_region
  aws_account_id  = var.aws_account_id
  resource_prefix = var.resource_prefix

  # VPC
  vpc_id                             = local.regional_outputs.core.vpc_id
  aws_service_base_security_group_id = local.regional_outputs.core.aws_service_base_security_group.id
  private_subnet_ids                 = local.regional_outputs.core.private_subnets
  public_subnet_ids                  = local.regional_outputs.core.public_subnets

  # Elasticache
  create_valkey_security_group = true
  create_valkey_subnet_group   = true

  # Lambdas ARNs
  lambda_rds_create_snapshot_arn                = local.regional_outputs.core.lambda_rds_create_snapshot.lambda_rds_create_snapshot.lambda_function_arn
  lambda_rds_delete_instance_arn                = local.regional_outputs.core.lambda_rds_delete_instance.lambda_rds_delete_instance.lambda_function_arn
  lambda_rds_restore_snapshot_arn               = local.regional_outputs.core.lambda_rds_restore_snapshot.lambda_rds_restore_snapshot.lambda_function_arn
  lambda_rds_modify_instance_arn                = local.regional_outputs.core.lambda_rds_modify_instance.lambda_rds_modify_instance.lambda_function_arn
  lambda_rds_delete_snapshot_arn                = local.regional_outputs.core.lambda_rds_delete_snapshot.lambda_rds_delete_snapshot.lambda_function_arn
  lambda_rds_status_check_arn                   = local.regional_outputs.core.lambda_rds_status_check.lambda_rds_status_check.lambda_function_arn
  lambda_rds_modify_instance_version_update_arn = local.regional_outputs.core.lambda_rds_modify_instance_version_update.lambda_rds_modify_instance_version_update.lambda_function_arn

  # Layers
  lambda_layer_oracledb_arn      = local.regional_outputs.core.layer_oracledb.layer_oracledb.lambda_layer_arn
  lambda_layer_tabulate_arn      = local.regional_outputs.core.layer_tabulate.layer_tabulate.lambda_layer_arn
  lambda_layer_valkey_client_arn = local.regional_outputs.core.layer_valkey_client.layer_valkey_client.lambda_layer_arn
  lambda_layer_request_arn       = local.regional_outputs.core.layer_request.layer_request.lambda_layer_arn

  create_lambda_secretsmanager_rds_oracle_password_rotation = false
  create_lambda_secretsmanager_rds_mysql_password_rotation  = false

  # Security Groups
  create_sg_internal_ips = true
  sg_internal_ips_list   = ["191.253.113.183/32"]
  create_sg_external_ips = true
  sg_external_ips_list   = ["191.253.113.183/32"]

  # ECS Cluster
  create_ecs_cluster             = true
  ecs_create_cloud_map_namespace = true

  # Load Balancer (ALB)
  create_alb_public            = true
  create_alb_internal          = true
  alb_public_certificate_arn   = local.regional_outputs.route53_domain.public_zones[var.resource_prefix].acm_certificate_arn
  alb_internal_certificate_arn = local.regional_outputs.route53_domain.public_zones[var.resource_prefix].acm_certificate_arn
}