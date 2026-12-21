variable "project_name" {
  description = "Project prefix used for API Gateway naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment name, also used as the API Gateway stage name."
  type        = string
}

variable "lambda_invoke_arns" {
  description = "Map of service name (hello-web, hello-api) to Lambda invoke ARN."
  type        = map(string)
}

variable "lambda_function_names" {
  description = "Map of service name (hello-web, hello-api) to Lambda function name."
  type        = map(string)
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days for API Gateway access logs."
  type        = number
  default     = 14
}

variable "api_logging_level" {
  description = "Execution logging level for API Gateway methods (OFF, ERROR, INFO)."
  type        = string
  default     = "INFO"
}

variable "throttling_burst_limit" {
  description = "API Gateway throttling burst limit."
  type        = number
  default     = 50
}

variable "throttling_rate_limit" {
  description = "API Gateway throttling steady-state rate limit (requests per second)."
  type        = number
  default     = 100
}

variable "create_api_gateway_account_role" {
  description = "Whether to bind the regional API Gateway CloudWatch Logs role in this workspace."
  type        = bool
  default     = true
}

variable "api_gateway_cloudwatch_role_arn" {
  description = "ARN of the IAM role allowing API Gateway to write logs to CloudWatch."
  type        = string
  default     = ""
}
