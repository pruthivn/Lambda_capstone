output "rest_api_id" {
  description = "ID of the API Gateway REST API."
  value       = aws_api_gateway_rest_api.this.id
}

output "rest_api_name" {
  description = "Name of the API Gateway REST API."
  value       = aws_api_gateway_rest_api.this.name
}

output "stage_invoke_url" {
  description = "Base HTTPS invoke URL for the deployed API Gateway stage."
  value       = aws_api_gateway_stage.this.invoke_url
}

output "access_log_group_name" {
  description = "CloudWatch Log Group name for API Gateway access logs."
  value       = aws_cloudwatch_log_group.api_gateway.name
}
