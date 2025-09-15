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

# Create a secure GitHub token using AWS Secrets Manager
resource "aws_secretsmanager_secret" "github_token" {
  name                    = "github-actions-runner-token-oidc"
  recovery_window_in_days = 0
  description             = "GitHub token for OIDC-based authentication"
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

module "github_oidc_runner" {
  source = "../.."

  # GitHub Configuration
  github_organization     = "your-org-name"
  github_token_secret_arn = aws_secretsmanager_secret.github_token.arn
  
  # OIDC Configuration (Recommended for production)
  enable_github_oidc     = true
  
  # Runner Configuration
  runner_name    = "my-secure-oidc-runner"
  runner_count   = 3
  compute_type   = "BUILD_GENERAL1_LARGE"
  runner_group   = "Production"
  runner_labels  = ["self-hosted", "linux", "x64", "production", "secure"]
  
  # Network Configuration
  vpc_id     = data.aws_vpc.default.id
  subnet_ids = data.aws_subnets.default.ids

  # Environment Variables
  environment_variables = {
    NODE_VERSION     = "18"
    PYTHON_VERSION   = "3.9"
    DOCKER_VERSION   = "20.10"
    AWS_DEFAULT_REGION = "us-east-1"
  }

  # Logging and Monitoring
  enable_cloudwatch_logs = true
  log_retention_days     = 30

  # Tags
  tags = {
    Project     = "GitHub Actions Runners"
    Environment = "Production"
    ManagedBy   = "Terraform"
    AuthMethod  = "OIDC"
    Security    = "High"
  }
}

# GitHub Actions workflow for OIDC authentication
resource "local_file" "github_workflow" {
  filename = "${path.module}/../github-actions-workflow.yml"
  
  content = <<-EOT
name: Secure CI/CD with OIDC
on: [push, pull_request]

permissions:
  contents: read
  id-token: write

jobs:
  build:
    runs-on: [self-hosted, linux, x64, production]
    
    steps:
      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${module.github_oidc_runner.github_oidc_role_arn}
          aws-region: us-east-1
      
      - name: Checkout
        uses: actions/checkout@v4
      
      - name: Get GitHub Token from Secrets Manager
        run: |
          GITHUB_TOKEN=$(aws secretsmanager get-secret-value --secret-id ${aws_secretsmanager_secret.github_token.id} --query SecretString --output text)
          echo "GITHUB_TOKEN=$GITHUB_TOKEN" >> $GITHUB_ENV
      
      - name: Run build
        run: |
          echo "Running secure build with OIDC authentication"
          echo "Node version: $${{ env.NODE_VERSION }}"
          echo "Runner type: $${{ runner.name }}"
          echo "Security: OIDC + Secrets Manager"
  EOT
}