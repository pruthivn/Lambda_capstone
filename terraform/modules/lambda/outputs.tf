output "function_name" {
  description = "Name of the provisioned Lambda function."
  value       = aws_lambda_function.this.function_name
}

output "function_arn" {
  description = "ARN of the provisioned Lambda function."
  value       = aws_lambda_function.this.arn
}

output "invoke_arn" {
  description = "Invoke ARN used by API Gateway integrations."
  value       = aws_lambda_function.this.invoke_arn
}

output "log_group_name" {
  description = "CloudWatch Log Group name for the Lambda function."
  value       = aws_cloudwatch_log_group.this.name
}
