# Platform Engineer Coding Test - Complete Solution

## 📋 Overview

The solution automatically monitors web application performance, detects slow API endpoints, and automatically restarts EC2 instances when performance thresholds are exceeded. This demonstrates end-to-end DevOps practices including monitoring, automation, and Infrastructure as Code.

## 🎯 Solution Architecture

```
Sumo Logic Alert → Lambda Function → EC2 Instance Restart → SNS Notification
```

1. **Sumo Logic** monitors logs and triggers alerts
2. **AWS Lambda** receives alerts and restarts EC2 instances
3. **Terraform** manages all infrastructure as code
4. **SNS** sends notifications about actions taken

---

## 📦 Part 1: Sumo Logic Query and Alert

### Task Description
Implement a Sumo Logic query to identify log entries where the response time of the `/api/data` endpoint exceeds 3 seconds, and create an alert that triggers when more than 5 such entries are detected within a 10-minute window.

### Implementation
- **Query**: Filters logs for `/api/data` endpoint with response time > 3 seconds
- **Alert**: Triggers when count exceeds 5 in a 10-minute rolling window
- **Multiple Query Formats**: Supports JSON, structured, and regex log formats

### Files
- `sumo_logic_query.txt` - Query and alert configuration

---

## ⚡ Part 2: AWS Lambda Function

### Task Description
Write a Python AWS Lambda function that gets triggered by Sumo Logic alerts. The function should restart a specified EC2 instance, log the action, and send a notification to an SNS topic.

### Implementation
- **Language**: Python 3.11
- **Features**:
  - Restarts running EC2 instances (reboot)
  - Starts stopped EC2 instances
  - Logs all actions to CloudWatch
  - Sends SNS notifications
  - Comprehensive error handling
  - Supports multiple event sources (direct, SNS, webhook)

### Files
- `lambda_function/lambda_function.py` - Main Lambda handler

---

## 🏗️ Part 3: Terraform Infrastructure as Code

### Task Description
Write Terraform scripts to deploy the EC2 instance, Lambda function, and SNS topic. Deploy the infrastructure and verify that resources are correctly created and the Lambda function works as expected.

### Implementation
- **Resources Managed**:
  - EC2 Instance (optional - can use existing)
  - Lambda Function
  - SNS Topic (optional - can use existing)
  - IAM Role and Policy (optional - can use existing)
  - Security Group (if creating new instance)
  - CloudWatch Log Group (optional)

- **Features**:
  - Supports existing resources (no recreation needed)
  - Least privilege IAM policies
  - Configurable via variables
  - Idempotent deployments

### Files
- `terraform/main.tf` - Main Terraform configuration
- `terraform/variables.tf` - Variable definitions
- `terraform/data.tf` - Data sources (AMI, VPC, etc.)
- `terraform/outputs.tf` - Output values
- `terraform/terraform.tfvars` - Configuration (your settings)
