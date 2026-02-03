# Terraform configuration using existing AWS resources
# Update these values with your actual resource ARNs and IDs

# AWS Region
aws_region = "eu-north-1"

# Environment
environment = "dev"

# Lambda Configuration
lambda_function_name = "ec2-restart-on-alert"
lambda_zip_file      = "lambda_function.zip"

# Use Existing Resources
existing_instance_id   = "i-0e4228caf194eeca9"
existing_sns_topic_arn = "arn:aws:sns:eu-north-1:204547862200:ec2-restart-alerts"
existing_iam_role_arn   = "arn:aws:iam::204547862200:role/lambda-ec2-restart-role"

# SNS Topic Name (for reference, not used if existing_sns_topic_arn is set)
sns_topic_name = "ec2-restart-alerts"

# Note: The following are ignored when using existing resources:
# - ec2_instance_name
# - ec2_instance_type
# - ec2_ami_id
