variable "project_name" {
  description = "Project prefix used for CloudWatch dashboards, alarms, and SNS topics."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (dev, staging, prod)."
  type        = string
}

variable "aws_region" {
  description = "AWS region where monitoring dashboards and widgets operate."
  type        = string
}

variable "lambda_function_names" {
  description = "Map of service name to Lambda function name for monitoring and alarms."
  type        = map(string)
}

variable "lambda_log_group_names" {
  description = "Map of service name to Lambda CloudWatch Log Group name."
  type        = map(string)
}

variable "api_gateway_name" {
  description = "Name of the API Gateway REST API monitored by alarms and dashboard widgets."
  type        = string
}

variable "lambda_error_rate_threshold_percent" {
  description = "Threshold percentage for Lambda error rate alarms."
  type        = number
  default     = 5
}

variable "lambda_duration_p99_threshold_ms" {
  description = "Threshold in milliseconds for Lambda P99 duration alarms."
  type        = number
  default     = 8000
}

variable "alert_email" {
  description = "Optional email address subscribed to the CloudWatch alarm SNS topic."
  type        = string
  default     = ""
}
