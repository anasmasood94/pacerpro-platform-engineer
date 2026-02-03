output "lambda_function_arn" {
  description = "ARN of the Lambda function"
  value       = aws_lambda_function.ec2_restart.arn
}

output "lambda_function_name" {
  description = "Name of the Lambda function"
  value       = aws_lambda_function.ec2_restart.function_name
}

output "sns_topic_arn" {
  description = "ARN of the SNS topic (created or existing)"
  value       = local.sns_topic_arn
}

# Local value to get instance ID (either created or existing)
locals {
  instance_id = var.existing_instance_id != "" ? var.existing_instance_id : try(aws_instance.webapp[0].id, "")
  instance_public_ip = var.existing_instance_id != "" ? try(data.aws_instance.existing[0].public_ip, "N/A") : try(aws_instance.webapp[0].public_ip, "N/A")
}

output "ec2_instance_id" {
  description = "ID of the EC2 instance (created or existing)"
  value       = local.instance_id
}

output "ec2_instance_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = local.instance_public_ip
}

output "ec2_instance_source" {
  description = "Whether instance was created or is existing"
  value       = var.existing_instance_id != "" ? "existing" : "created"
}

output "lambda_invoke_url" {
  description = "How to invoke the Lambda function"
  value       = "Use AWS CLI: aws lambda invoke --function-name ${aws_lambda_function.ec2_restart.function_name} --payload '{\"instance_id\":\"${local.instance_id}\",\"alert_name\":\"Test Alert\"}' response.json"
}
