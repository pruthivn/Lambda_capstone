variable "project_name" {
  description = "Project prefix used for resource naming."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (dev, staging, prod)."
  type        = string
}

variable "aws_region" {
  description = "AWS region where the VPC and VPC endpoints are provisioned."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
}

variable "public_subnet_cidrs" {
  description = "List of two CIDR blocks for public subnets across two availability zones."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "public_subnet_cidrs must contain exactly 2 CIDR blocks."
  }
}

variable "private_subnet_cidrs" {
  description = "List of two CIDR blocks for private subnets across two availability zones."
  type        = list(string)

  validation {
    condition     = length(var.private_subnet_cidrs) == 2
    error_message = "private_subnet_cidrs must contain exactly 2 CIDR blocks."
  }
}

variable "enable_nat_gateway" {
  description = "Whether to provision a NAT Gateway for outbound internet access from private subnets."
  type        = bool
  default     = false
}

variable "enable_xray_vpc_endpoint" {
  description = "Whether to provision an AWS PrivateLink Interface VPC Endpoint for AWS X-Ray."
  type        = bool
  default     = true
}

variable "enable_vpc_flow_logs" {
  description = "Whether to enable VPC Flow Logs delivered to CloudWatch Logs."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "CloudWatch log retention in days for VPC Flow Logs."
  type        = number
  default     = 14
}
