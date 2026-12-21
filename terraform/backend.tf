terraform {
  # Remote S3 state storage with native S3 state locking (`use_lockfile = true`, Terraform >= 1.10)
  # and workspace separation. Bucket and region are supplied via `-backend-config` at `terraform init`.
  backend "s3" {
    key                  = "lambda-capstone/terraform.tfstate"
    workspace_key_prefix = "workspaces"
    encrypt              = true
    use_lockfile         = true
  }
}
