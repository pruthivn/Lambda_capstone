variable "project_name" {
  description = "Project prefix used for Lambda function and log group naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (dev, staging, prod)."
  type        = string
}

variable "service_name" {
  description = "Name of the microservice (e.g., hello-web, hello-api)."
  type        = string
}

variable "image_uri" {
  description = "Full ECR container image URI (including tag or digest) for the Lambda function."
  type        = string
}

variable "execution_role_arn" {
  description = "ARN of the IAM execution role assumed by the Lambda function."
  type        = string
}

variable "architecture" {
  description = "Instruction set architecture for the Lambda container image (x86_64 or arm64)."
  type        = string
  default     = "x86_64"

  validation {
    condition     = contains(["x86_64", "arm64"], var.architecture)
    error_message = "architecture must be x86_64 or arm64."
  }
}

variable "memory_size" {
  description = "Amount of memory in MB allocated to the Lambda function."
  type        = number
  default     = 256
}

variable "timeout" {
  description = "Function execution timeout in seconds (must stay below API Gateway 29s limit)."
  type        = number
  default     = 10
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention period in days."
  type        = number
  default     = 14
}

variable "log_level" {
  description = "Powertools structured logging level (DEBUG, INFO, WARNING, ERROR)."
  type        = string
  default     = "INFO"
}

variable "attach_to_vpc" {
  description = "Whether to attach the Lambda function to private VPC subnets."
  type        = bool
  default     = true
}

variable "subnet_ids" {
  description = "Private subnet IDs for Lambda VPC connectivity."
  type        = list(string)
  default     = []
}

variable "security_group_ids" {
  description = "Security group IDs assigned to Lambda Hyperplane ENIs."
  type        = list(string)
  default     = []
}

variable "reserved_concurrent_executions" {
  description = "Optional reserved concurrency limit (-1 or null leaves unreserved)."
  type        = number
  default     = null
}

variable "environment_variables" {
  description = "Additional environment variables merged into the Lambda configuration."
  type        = map(string)
  default     = {}
}
