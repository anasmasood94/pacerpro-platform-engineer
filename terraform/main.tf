terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# Data source to get existing SNS topic (if provided)
# Extract topic name from ARN: arn:aws:sns:region:account:topic-name
data "aws_sns_topic" "existing" {
  count = var.existing_sns_topic_arn != "" ? 1 : 0
  name  = split(":", var.existing_sns_topic_arn)[5]  # Extract topic name from ARN
}

# Note: For existing IAM role, we use the ARN directly - no data source needed

# Data source to get the current AWS account ID
data "aws_caller_identity" "current" {}

# Data source to get the default VPC (or use a specific VPC)
data "aws_vpc" "default" {
  default = true
}

# Data source to get availability zones
data "aws_availability_zones" "available" {
  state = "available"
}

# Get default subnets
data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

# SNS Topic for notifications (only create if existing_sns_topic_arn is not provided)
resource "aws_sns_topic" "ec2_restart_alerts" {
  count = var.existing_sns_topic_arn == "" ? 1 : 0
  name  = var.sns_topic_name

  tags = {
    Name        = "EC2 Restart Alerts"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Local value to get SNS topic ARN (either created or existing)
locals {
  sns_topic_arn = var.existing_sns_topic_arn != "" ? var.existing_sns_topic_arn : aws_sns_topic.ec2_restart_alerts[0].arn
}

# SNS Topic Subscription (optional - uncomment and configure as needed)
# resource "aws_sns_topic_subscription" "email" {
#   topic_arn = aws_sns_topic.ec2_restart_alerts.arn
#   protocol  = "email"
#   endpoint  = var.notification_email
# }

# IAM Role for Lambda Function (only create if existing_iam_role_arn is not provided)
resource "aws_iam_role" "lambda_role" {
  count = var.existing_iam_role_arn == "" ? 1 : 0
  name  = "${var.lambda_function_name}-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "lambda.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name        = "${var.lambda_function_name}-role"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# IAM Policy for Lambda - Least Privilege (only create if using new role)
resource "aws_iam_role_policy" "lambda_policy" {
  count = var.existing_iam_role_arn == "" ? 1 : 0
  name  = "${var.lambda_function_name}-policy"
  role  = aws_iam_role.lambda_role[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "logs:CreateLogGroup",
          "logs:CreateLogStream",
          "logs:PutLogEvents"
        ]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeInstances",
          "ec2:StartInstances",
          "ec2:RebootInstances"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "sns:Publish",
          "sns:ListTopics"
        ]
        Resource = local.sns_topic_arn
      }
    ]
  })
}

# Local value to get IAM role ARN (either created or existing)
locals {
  lambda_role_arn = var.existing_iam_role_arn != "" ? var.existing_iam_role_arn : aws_iam_role.lambda_role[0].arn
}

# Lambda Function
resource "aws_lambda_function" "ec2_restart" {
  filename         = var.lambda_zip_file
  function_name    = var.lambda_function_name
  role             = local.lambda_role_arn
  handler          = "lambda_function.lambda_handler"
  runtime          = "python3.11"
  timeout          = 60
  memory_size      = 256

  source_code_hash = filebase64sha256(var.lambda_zip_file)

  environment {
    variables = {
      SNS_TOPIC_ARN  = local.sns_topic_arn
      SNS_TOPIC_NAME = var.sns_topic_name
    }
  }

  tags = {
    Name        = var.lambda_function_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# CloudWatch Log Group for Lambda (optional - Lambda will create it automatically if needed)
resource "aws_cloudwatch_log_group" "lambda_logs" {
  count             = var.create_cloudwatch_log_group ? 1 : 0
  name              = "/aws/lambda/${var.lambda_function_name}"
  retention_in_days = 7

  tags = {
    Name        = "${var.lambda_function_name}-logs"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Data source to reference existing EC2 instance (if provided)
data "aws_instance" "existing" {
  count       = var.existing_instance_id != "" ? 1 : 0
  instance_id = var.existing_instance_id
}

# EC2 Instance (only create if existing_instance_id is not provided)
resource "aws_instance" "webapp" {
  count         = var.existing_instance_id == "" ? 1 : 0
  ami           = local.ec2_ami_id
  instance_type = var.ec2_instance_type
  subnet_id     = data.aws_subnets.default.ids[0]

  vpc_security_group_ids = [aws_security_group.webapp[0].id]

  user_data = <<-EOF
              #!/bin/bash
              # Install and configure web application
              yum update -y
              # Add your application setup here
              EOF

  tags = {
    Name        = var.ec2_instance_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

# Security Group for EC2 Instance (only create if creating new instance)
resource "aws_security_group" "webapp" {
  count       = var.existing_instance_id == "" ? 1 : 0
  name        = "${var.ec2_instance_name}-sg"
  description = "Security group for web application EC2 instance"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "${var.ec2_instance_name}-sg"
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}

