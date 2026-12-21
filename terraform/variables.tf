variable "aws_region" {
  description = "AWS region where all workload resources are deployed."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project prefix used across all AWS resources."
  type        = string
  default     = "lambda-capstone"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "environment" {
  description = "Target deployment environment (dev, staging, prod)."
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment must be one of: dev, staging, prod."
  }
}

variable "vpc_cidr" {
  description = "CIDR block for the environment VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Two CIDR blocks for public subnets across two availability zones."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Two CIDR blocks for private subnets across two availability zones."
  type        = list(string)
  default     = ["10.0.11.0/24", "10.0.12.0/24"]
}

variable "attach_lambda_to_vpc" {
  description = "Whether Lambda functions run attached to VPC private subnets."
  type        = bool
  default     = true
}

variable "enable_nat_gateway" {
  description = "Whether to create a NAT Gateway in the VPC (disabled by default to minimize cost)."
  type        = bool
  default     = false
}

variable "enable_xray_vpc_endpoint" {
  description = "Whether to provision an X-Ray PrivateLink Interface VPC Endpoint for VPC-attached Lambdas."
  type        = bool
  default     = true
}

variable "enable_vpc_flow_logs" {
  description = "Whether to enable VPC Flow Logs to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "image_tag_mutability" {
  description = "ECR tag mutability setting (MUTABLE or IMMUTABLE)."
  type        = string
  default     = "IMMUTABLE"
}

variable "initial_image_tag" {
  description = "Initial container image tag in ECR used when provisioning Lambda functions."
  type        = string
  default     = "bootstrap-v2"
}

variable "lambda_architecture" {
  description = "CPU architecture for Lambda container images (x86_64 or arm64)."
  type        = string
  default     = "x86_64"
}

variable "web_memory_size" {
  description = "Memory in MB allocated to the hello-web Lambda function."
  type        = number
  default     = 256
}

variable "api_memory_size" {
  description = "Memory in MB allocated to the hello-api Lambda function."
  type        = number
  default     = 256
}

variable "lambda_timeout" {
  description = "Timeout in seconds for Lambda functions."
  type        = number
  default     = 10
}

variable "reserved_concurrent_executions" {
  description = "Optional reserved concurrency per Lambda function (null leaves unreserved)."
  type        = number
  default     = null
}

variable "log_retention_days" {
  description = "CloudWatch log group retention period in days."
  type        = number
  default     = 14
}

variable "log_level" {
  description = "Application Powertools logging level."
  type        = string
  default     = "INFO"
}

variable "api_logging_level" {
  description = "API Gateway stage execution logging level (OFF, ERROR, INFO)."
  type        = string
  default     = "INFO"
}

variable "throttling_burst_limit" {
  description = "API Gateway throttling burst limit."
  type        = number
  default     = 50
}

variable "throttling_rate_limit" {
  description = "API Gateway throttling steady-state RPS limit."
  type        = number
  default     = 100
}

variable "create_api_gateway_account_role" {
  description = "Whether to manage the regional API Gateway CloudWatch Logs account role from this workspace."
  type        = bool
  default     = true
}

variable "lambda_error_rate_threshold_percent" {
  description = "CloudWatch alarm threshold percentage for Lambda error rate."
  type        = number
  default     = 5
}

variable "lambda_duration_p99_threshold_ms" {
  description = "CloudWatch alarm threshold in milliseconds for Lambda P99 duration."
  type        = number
  default     = 8000
}

variable "alert_email" {
  description = "Optional email address to subscribe to the CloudWatch alerts SNS topic."
  type        = string
  default     = ""
}
