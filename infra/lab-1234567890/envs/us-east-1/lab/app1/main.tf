module "app" {
  source = "git::https://github.com/ggdaboit/tofu-aws-application.git?ref=main"

  # General
  aws_account_id  = var.aws_account_id
  aws_region      = var.aws_region
  resource_prefix = var.resource_prefix
  environment     = var.environment

  # VPC / Security Groups
  vpc_id = local.regional_outputs.core.vpc_id

  # Optional: External access to RDS (e.g. VPN, on-premises)
  # create_sg_rds_external_access = true
  # rds_external_access_cidrs     = ["192.168.1.0/32"]

  # DNS
  route53_subdomain = local.regional_outputs.route53_domain.public_zones[var.resource_prefix].subdomain

  # Route53 ALIAS records
  public_route53_zone = {
    zone_id      = local.regional_outputs.route53_domain.public_zones[var.resource_prefix].zone_id
    alb_dns_name = local.vpc_scoped_outputs.core.alb_dns_name["public"]
    alb_zone_id  = local.vpc_scoped_outputs.core.alb_zone_id["public"]
  }

  internal_route53_zone = {
    zone_id      = local.regional_outputs.route53_domain.private_zones[var.resource_prefix].zone_id
    alb_dns_name = local.vpc_scoped_outputs.core.alb_dns_name["internal"]
    alb_zone_id  = local.vpc_scoped_outputs.core.alb_zone_id["internal"]
  }

  # Example: public zone pointing to internal ALB
  # public_route53_zone = {
  #   zone_id      = local.regional_outputs.route53_domain.public_zones[var.resource_prefix].zone_id
  #   alb_dns_name = local.vpc_scoped_outputs.core.alb_dns_name["internal"]
  #   alb_zone_id  = local.vpc_scoped_outputs.core.alb_zone_id["internal"]
  # }

  # RDS (single instance)
  db_instance = [
    {
      # Parameter / option groups
      parameter_group_name = "pg-oracle-se2-19-t3-medium"
      option_group_name    = "og-oracle-se2-19-america-sao-paulo"

      # Instance sizing / storage
      instance_class    = "db.t3.medium"
      allocated_storage = 220
      storage_type      = "gp3"
      # Optional (when supported by storage_type)
      # iops               = 12000
      # storage_throughput = 500
      multi_az = false

      # Credentials (ignored when restoring from snapshot)
      username = "master"

      # Networking
      db_subnet_group_name = local.regional_outputs.core.db_private_subnet_group.name

      # Optional: Additional SGs to attach directly to RDS
      vpc_security_group_ids = concat(
        [local.regional_outputs.core.aws_database_security_group.id]
      )

      # Backups / snapshots
      # Optional: RDS snapshot ARN to restore from
      snapshot_identifier     = "arn:aws:rds:us-east-1:123456789012:snapshot:app-snapshot-20260101"
      backup_retention_period = 7

      # Lifecycle / protection
      deletion_protection = false
      skip_final_snapshot = true

      # Monitoring
      monitoring_interval          = 0
      monitoring_role_arn          = local.global_outputs.core.iam_roles.rds_enhanced_monitoring.arn
      performance_insights_enabled = false

      # IAM associations
      db_instance_role_associations = {
        S3_INTEGRATION = local.global_outputs.core.iam_roles.rds_s3_integration.arn
      }
    }
  ]

  # ECS
  create_ecs_services          = true
  cluster_arn                  = local.vpc_scoped_outputs.core.ecs_cluster_arn
  cloud_map_namespace_id       = local.vpc_scoped_outputs.core.ecs_cluster_cloud_map_namespace_id
  private_subnet_ids           = local.regional_outputs.core.private_subnets
  alb_public_security_group_id    = local.vpc_scoped_outputs.core.alb_security_group_id["public"]
  alb_internal_security_group_id   = local.vpc_scoped_outputs.core.alb_security_group_id["internal"]
  service_connect_namespace_arn    = local.vpc_scoped_outputs.core.ecs_cluster_cloud_map_namespace_arn

  ecs_timezone = "America/Sao_Paulo"
  ecs_region   = "BR"
  ecs_language = "pt"

  ecs_app_backend = {
    image                    = "1.0.0"
    desired_count            = 2
    autoscaling_min_capacity = 2
    autoscaling_max_capacity = 10

    # Default uses spot instances. To use on-demand instead:
    # capacity_provider_strategy = {
    #   on_demand = { capacity_provider = "on_demand", weight = 1, base = 1 }
    # }
    # cloudwatch_log_group_retention_in_days = 7
  }

  ecs_app_frontend = {
    image                    = "1.0.0"
    desired_count            = 2
    autoscaling_min_capacity = 2
    autoscaling_max_capacity = 10

    # Default uses spot instances. To use on-demand instead:
    # capacity_provider_strategy = {
    #   on_demand = { capacity_provider = "on_demand", weight = 1, base = 1 }
    # }
    # cloudwatch_log_group_retention_in_days = 7
  }

  # ALB Listener Rules
  alb_internal_https_listener_arn = local.vpc_scoped_outputs.core.alb_listener_arn["internal"]["https"]
  alb_public_https_listener_arn = local.vpc_scoped_outputs.core.alb_listener_arn["public"]["https"]

  # Elasticache Valkey
  valkey_endpoint          = local.vpc_scoped_outputs.core.elasticache_valkey.replication_group_primary_endpoint_address
  valkey_security_group_id = local.vpc_scoped_outputs.core.elasticache_valkey.security_group_id

  # Environment Schedule
  environment_schedule = {
    timezone = "America/Sao_Paulo"
    start_stop = {
      start = { schedule_expression = "cron(30 7 ? * MON-FRI *)" }
      stop  = { schedule_expression = "cron(0 18 ? * MON-FRI *)" }
    }
  }

  # Lambdas
  lambda_rds_start_stop_instance_function_arn = local.regional_outputs.core.lambda_rds_start_stop_instance.lambda_rds_start_stop_instance.lambda_function_arn
  lambda_rds_oracle_execute_sql_statements    = local.vpc_scoped_outputs.core.lambda_rds_oracle_execute_sql_statements.lambda_rds_oracle_execute_sql_statements.lambda_function_name
  lambda_rds_oracle_update_users_credentials  = local.vpc_scoped_outputs.core.lambda_rds_oracle_update_users_credentials.lambda_rds_oracle_update_users_credentials.lambda_function_name

  # S3
  # enabled only in the production environment
  create_bucket_files = true
  create_bucket_temp  = true

  # Tags
  default_tags = local.default_tags
}
