terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 4.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

# Create a Secrets Manager secret for GitHub token (recommended)
resource "aws_secretsmanager_secret" "github_token" {
  name                    = "github-actions-runner-token"
  recovery_window_in_days = 0
}

# The secret value should be set securely, not hardcoded
# Use AWS Console, CLI, or a secure method to set the secret value
# aws secretsmanager put-secret-value --secret-id ${aws_secretsmanager_secret.github_token.id} --secret-string "ghp_your_actual_github_token_here"

resource "aws_secretsmanager_secret_version" "github_token" {
  secret_id = aws_secretsmanager_secret.github_token.id
  # Secret value should be set externally, not in Terraform code
  # This resource will fail until the secret value is set
  lifecycle {
    ignore_changes = [secret_string]
  }
}

# Get default VPC and subnets
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}

module "github_org_runner" {
  source = "../.."

  github_organization     = "your-org-name"
  github_token_secret_arn = aws_secretsmanager_secret_version.github_token.arn
  
  runner_name    = "my-org-runner"
  runner_count   = 3
  compute_type   = "BUILD_GENERAL1_LARGE"
  runner_group   = "Production"
  runner_labels  = ["self-hosted", "linux", "x64", "production", "high-memory"]
  
  vpc_id     = data.aws_vpc.default.id
  subnet_ids = data.aws_subnets.default.ids

  environment_variables = {
    NODE_VERSION    = "18"
    PYTHON_VERSION  = "3.9"
    DOCKER_VERSION  = "20.10"
    AWS_DEFAULT_REGION = "us-east-1"
  }

  enable_cloudwatch_logs = true
  log_retention_days     = 7

  tags = {
    Project     = "GitHub Actions Runners"
    Environment = "Production"
    ManagedBy   = "Terraform"
    RunnerType  = "Organization"
  }
}