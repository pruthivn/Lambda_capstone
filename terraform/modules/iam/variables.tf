variable "project_name" {
  description = "Project prefix used for IAM role and policy naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (dev, staging, prod)."
  type        = string
}

variable "aws_region" {
  description = "AWS region for scoping CloudWatch Log Group ARNs."
  type        = string
}

variable "service_names" {
  description = "List of Lambda microservice names requiring dedicated execution roles."
  type        = list(string)
}

variable "attach_to_vpc" {
  description = "Whether Lambda functions attach to the VPC and require ENI management permissions."
  type        = bool
  default     = true
}

variable "create_api_gateway_cloudwatch_role" {
  description = "Whether to create the regional IAM role for API Gateway CloudWatch logging."
  type        = bool
  default     = true
}
