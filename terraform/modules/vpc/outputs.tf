output "vpc_id" {
  description = "ID of the created VPC."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "IDs of the two public subnets across two availability zones."
  value       = aws_subnet.public[*].id
}

output "private_subnet_ids" {
  description = "IDs of the two private subnets across two availability zones."
  value       = aws_subnet.private[*].id
}

output "lambda_security_group_id" {
  description = "ID of the security group assigned to VPC-attached Lambda functions."
  value       = aws_security_group.lambda.id
}

output "availability_zones" {
  description = "Availability zones used for the VPC subnets."
  value       = local.azs
}
