output "state_bucket_name" {
  description = "Name of the S3 bucket storing Terraform remote state and native S3 lockfiles."
  value       = aws_s3_bucket.terraform_state.id
}

output "github_actions_role_arn" {
  description = "IAM role ARN for GitHub Actions OIDC authentication (empty if github_repository was not set)."
  value       = var.github_repository != "" ? aws_iam_role.github_actions[0].arn : ""
}
