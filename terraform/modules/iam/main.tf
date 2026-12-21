data "aws_caller_identity" "current" {}

locals {
  services    = toset(var.service_names)
  name_prefix = "${var.project_name}-${var.environment}"
}

# -----------------------------------------------------------------------------
# Lambda Execution Roles (One Scoped Role per Microservice)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    sid     = "AllowLambdaServiceAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_execution" {
  for_each = local.services

  name               = "${local.name_prefix}-${each.key}-exec-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json

  tags = {
    Service = each.key
  }
}

data "aws_iam_policy_document" "lambda_observability" {
  for_each = local.services

  statement {
    sid    = "AllowWriteToFunctionLogGroupOnly"
    effect = "Allow"
    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
    ]
    resources = [
      "arn:aws:logs:${var.aws_region}:${data.aws_caller_identity.current.account_id}:log-group:/aws/lambda/${local.name_prefix}-${each.key}:*",
    ]
  }
}

resource "aws_iam_role_policy" "lambda_observability" {
  for_each = local.services

  name   = "${local.name_prefix}-${each.key}-observability-policy"
  role   = aws_iam_role.lambda_execution[each.key].id
  policy = data.aws_iam_policy_document.lambda_observability[each.key].json
}

resource "aws_iam_role_policy_attachment" "lambda_xray_access" {
  for_each = local.services

  role       = aws_iam_role.lambda_execution[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/AWSXRayDaemonWriteAccess"
}

resource "aws_iam_role_policy_attachment" "lambda_vpc_access" {
  for_each = var.attach_to_vpc ? local.services : toset([])

  role       = aws_iam_role.lambda_execution[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSLambdaVPCAccessExecutionRole"
}

# -----------------------------------------------------------------------------
# API Gateway CloudWatch Logging Role (Regional Account Setting)
# -----------------------------------------------------------------------------
data "aws_iam_policy_document" "api_gateway_assume_role" {
  count = var.create_api_gateway_cloudwatch_role ? 1 : 0

  statement {
    sid     = "AllowAPIGatewayAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["apigateway.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "api_gateway_cloudwatch" {
  count = var.create_api_gateway_cloudwatch_role ? 1 : 0

  name               = "${local.name_prefix}-apigw-cw-role"
  assume_role_policy = data.aws_iam_policy_document.api_gateway_assume_role[0].json
}

resource "aws_iam_role_policy_attachment" "api_gateway_cloudwatch" {
  count = var.create_api_gateway_cloudwatch_role ? 1 : 0

  role       = aws_iam_role.api_gateway_cloudwatch[0].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonAPIGatewayPushToCloudWatchLogs"
}
