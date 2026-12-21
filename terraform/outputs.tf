output "environment" {
  description = "Active deployment environment derived from Terraform workspace."
  value       = local.environment
}

output "vpc_id" {
  description = "ID of the VPC created for this environment."
  value       = module.vpc.vpc_id
}

output "private_subnet_ids" {
  description = "Private subnet IDs used by Lambda functions."
  value       = module.vpc.private_subnet_ids
}

output "ecr_repository_urls" {
  description = "Map of service names to ECR repository URLs."
  value       = module.ecr.repository_urls
}

output "lambda_function_names" {
  description = "Map of service names to Lambda function names."
  value       = { for k, m in module.lambdas : k => m.function_name }
}

output "api_gateway_url" {
  description = "Public HTTPS invoke URL for the deployed API Gateway stage."
  value       = module.api_gateway.stage_invoke_url
}

output "cloudwatch_dashboard_name" {
  description = "Name of the CloudWatch observability dashboard."
  value       = module.monitoring.dashboard_name
}

output "sns_alerts_topic_arn" {
  description = "ARN of the SNS topic for CloudWatch alarm notifications."
  value       = module.monitoring.sns_topic_arn
}
