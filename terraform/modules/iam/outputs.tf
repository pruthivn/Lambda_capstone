output "lambda_execution_role_arns" {
  description = "Map of service name to dedicated Lambda execution role ARN."
  value       = { for k, role in aws_iam_role.lambda_execution : k => role.arn }
}

output "lambda_execution_role_names" {
  description = "Map of service name to dedicated Lambda execution role name."
  value       = { for k, role in aws_iam_role.lambda_execution : k => role.name }
}

output "api_gateway_cloudwatch_role_arn" {
  description = "IAM role ARN allowing API Gateway to push logs to CloudWatch."
  value       = var.create_api_gateway_cloudwatch_role ? aws_iam_role.api_gateway_cloudwatch[0].arn : ""
}
