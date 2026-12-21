locals {
  environment = terraform.workspace != "default" ? terraform.workspace : var.environment

  services = {
    "hello-web" = {
      memory_size = var.web_memory_size
      timeout     = var.lambda_timeout
    }
    "hello-api" = {
      memory_size = var.api_memory_size
      timeout     = var.lambda_timeout
    }
  }

  service_names = keys(local.services)
}

check "workspace_environment_alignment" {
  assert {
    condition     = terraform.workspace == "default" || terraform.workspace == var.environment
    error_message = "Active Terraform workspace (${terraform.workspace}) does not match var.environment (${var.environment})."
  }
}

module "vpc" {
  source = "./modules/vpc"

  project_name             = var.project_name
  environment              = local.environment
  aws_region               = var.aws_region
  vpc_cidr                 = var.vpc_cidr
  public_subnet_cidrs      = var.public_subnet_cidrs
  private_subnet_cidrs     = var.private_subnet_cidrs
  enable_nat_gateway       = var.enable_nat_gateway
  enable_xray_vpc_endpoint = var.attach_lambda_to_vpc && var.enable_xray_vpc_endpoint
  enable_vpc_flow_logs     = var.enable_vpc_flow_logs
  flow_log_retention_days  = var.log_retention_days
}

module "ecr" {
  source = "./modules/ecr"

  project_name         = var.project_name
  environment          = local.environment
  service_names        = local.service_names
  image_tag_mutability = var.image_tag_mutability
}

module "iam" {
  source = "./modules/iam"

  project_name                       = var.project_name
  environment                        = local.environment
  aws_region                         = var.aws_region
  service_names                      = local.service_names
  attach_to_vpc                      = var.attach_lambda_to_vpc
  create_api_gateway_cloudwatch_role = var.create_api_gateway_account_role
}

module "lambdas" {
  source   = "./modules/lambda"
  for_each = local.services

  project_name                   = var.project_name
  environment                    = local.environment
  service_name                   = each.key
  image_uri                      = "${module.ecr.repository_urls[each.key]}:${var.initial_image_tag}"
  execution_role_arn             = module.iam.lambda_execution_role_arns[each.key]
  architecture                   = var.lambda_architecture
  memory_size                    = each.value.memory_size
  timeout                        = each.value.timeout
  log_retention_days             = var.log_retention_days
  log_level                      = var.log_level
  attach_to_vpc                  = var.attach_lambda_to_vpc
  subnet_ids                     = var.attach_lambda_to_vpc ? module.vpc.private_subnet_ids : []
  security_group_ids             = var.attach_lambda_to_vpc ? [module.vpc.lambda_security_group_id] : []
  reserved_concurrent_executions = var.reserved_concurrent_executions
}

module "api_gateway" {
  source = "./modules/api_gateway"

  project_name                    = var.project_name
  environment                     = local.environment
  lambda_invoke_arns              = { for k, m in module.lambdas : k => m.invoke_arn }
  lambda_function_names           = { for k, m in module.lambdas : k => m.function_name }
  log_retention_days              = var.log_retention_days
  api_logging_level               = var.api_logging_level
  throttling_burst_limit          = var.throttling_burst_limit
  throttling_rate_limit           = var.throttling_rate_limit
  create_api_gateway_account_role = var.create_api_gateway_account_role
  api_gateway_cloudwatch_role_arn = module.iam.api_gateway_cloudwatch_role_arn
}

module "monitoring" {
  source = "./modules/monitoring"

  project_name                        = var.project_name
  environment                         = local.environment
  aws_region                          = var.aws_region
  lambda_function_names               = { for k, m in module.lambdas : k => m.function_name }
  lambda_log_group_names              = { for k, m in module.lambdas : k => m.log_group_name }
  api_gateway_name                    = module.api_gateway.rest_api_name
  lambda_error_rate_threshold_percent = var.lambda_error_rate_threshold_percent
  lambda_duration_p99_threshold_ms    = var.lambda_duration_p99_threshold_ms
  alert_email                         = var.alert_email
}
