locals {
  function_name = "${var.project_name}-${var.environment}-${var.service_name}"

  base_env_vars = {
    ENVIRONMENT                  = var.environment
    SERVICE_NAME                 = var.service_name
    POWERTOOLS_SERVICE_NAME      = var.service_name
    POWERTOOLS_METRICS_NAMESPACE = "${var.project_name}/${var.environment}"
    POWERTOOLS_LOG_LEVEL         = var.log_level
  }
}

# Explicit CloudWatch Log Group with defined retention (never unlimited)
resource "aws_cloudwatch_log_group" "this" {
  name              = "/aws/lambda/${local.function_name}"
  retention_in_days = var.log_retention_days

  tags = {
    Service = var.service_name
  }
}

resource "aws_lambda_function" "this" {
  function_name                  = local.function_name
  role                           = var.execution_role_arn
  package_type                   = "Image"
  image_uri                      = var.image_uri
  architectures                  = [var.architecture]
  memory_size                    = var.memory_size
  timeout                        = var.timeout
  reserved_concurrent_executions = var.reserved_concurrent_executions

  tracing_config {
    mode = "Active"
  }

  dynamic "vpc_config" {
    for_each = var.attach_to_vpc ? [1] : []
    content {
      subnet_ids         = var.subnet_ids
      security_group_ids = var.security_group_ids
    }
  }

  environment {
    variables = merge(local.base_env_vars, var.environment_variables)
  }

  depends_on = [aws_cloudwatch_log_group.this]

  # CI/CD (update-lambda.yml) rolls out immutable SHA tags via aws lambda update-function-code.
  # Ignoring image_uri prevents subsequent Terraform infra runs from reverting live deployments.
  lifecycle {
    ignore_changes = [image_uri]
  }

  tags = {
    Service = var.service_name
  }
}
