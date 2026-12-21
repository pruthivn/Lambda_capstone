variable "project_name" {
  description = "Project prefix used for ECR repository names."
  type        = string
}

variable "environment" {
  description = "Deployment environment name (dev, staging, prod)."
  type        = string
}

variable "service_names" {
  description = "List of microservice names requiring dedicated ECR repositories."
  type        = list(string)
}

variable "image_tag_mutability" {
  description = "Image tag mutability setting for ECR repositories (MUTABLE or IMMUTABLE)."
  type        = string
  default     = "IMMUTABLE"

  validation {
    condition     = contains(["MUTABLE", "IMMUTABLE"], var.image_tag_mutability)
    error_message = "image_tag_mutability must be MUTABLE or IMMUTABLE."
  }
}

variable "max_image_count" {
  description = "Maximum number of tagged images to retain per ECR repository."
  type        = number
  default     = 10
}
