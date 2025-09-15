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

# Securely manage GitHub token using environment variable or variable file
# NEVER hardcode tokens in version control

variable "github_token" {
  description = "GitHub personal access token with repo scope"
  type        = string
  sensitive   = true
}

module "github_repo_runner" {
  source = "../.."

  github_repository_url = "https://github.com/your-org/your-repo"
  github_token          = var.github_token
  
  runner_name    = "my-repo-runner"
  runner_count   = 2
  compute_type   = "BUILD_GENERAL1_MEDIUM"
  runner_labels  = ["self-hosted", "linux", "x64", "my-custom-label"]
  
  vpc_id     = data.aws_vpc.default.id
  subnet_ids = data.aws_subnets.default.ids

  environment_variables = {
    NODE_VERSION = "18"
    PYTHON_VERSION = "3.9"
  }

  tags = {
    Project     = "GitHub Actions Runners"
    Environment = "Production"
    ManagedBy   = "Terraform"
  }
}