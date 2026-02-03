variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"
}

variable "lambda_function_name" {
  description = "Name of the Lambda function"
  type        = string
  default     = "ec2-restart-on-alert"
}

variable "lambda_zip_file" {
  description = "Path to the Lambda function zip file (relative to terraform directory)"
  type        = string
  default     = "lambda_function.zip"
}

variable "sns_topic_name" {
  description = "Name of the SNS topic for alerts"
  type        = string
  default     = "ec2-restart-alerts"
}

variable "notification_email" {
  description = "Email address for SNS notifications (optional)"
  type        = string
  default     = ""
}

variable "ec2_instance_name" {
  description = "Name tag for the EC2 instance"
  type        = string
  default     = "webapp-instance"
}

variable "ec2_instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "ec2_ami_id" {
  description = "AMI ID for the EC2 instance (Amazon Linux 2)"
  type        = string
  default     = ""  # Will use data source if not provided
}

variable "existing_instance_id" {
  description = "ID of existing EC2 instance to use (leave empty to create new instance)"
  type        = string
  default     = ""
}

variable "existing_sns_topic_arn" {
  description = "ARN of existing SNS topic to use (leave empty to create new topic)"
  type        = string
  default     = ""
}

variable "existing_iam_role_arn" {
  description = "ARN of existing IAM role to use for Lambda (leave empty to create new role)"
  type        = string
  default     = ""
}

variable "create_cloudwatch_log_group" {
  description = "Whether to create CloudWatch log group (Lambda creates it automatically if false)"
  type        = bool
  default     = false
}
