variable "aws_region" {
  description = "AWS region where the Terraform remote state bucket is provisioned."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project prefix used to name bootstrap resources."
  type        = string
  default     = "lambda-capstone"

  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "project_name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "state_bucket_name" {
  description = "Optional custom S3 bucket name for Terraform state. Leave empty to generate a unique account-scoped name."
  type        = string
  default     = ""
}

variable "github_repository" {
  description = "Optional GitHub repository (owner/repo) to configure an OIDC provider and CI/CD deploy role."
  type        = string
  default     = ""
}

variable "create_github_oidc_provider" {
  description = "Whether to create the GitHub OIDC provider (set false if token.actions.githubusercontent.com already exists in the AWS account)."
  type        = bool
  default     = true
}
