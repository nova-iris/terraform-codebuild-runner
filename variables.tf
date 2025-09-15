variable "github_repository_url" {
  description = "GitHub repository URL for the runner (e.g., https://github.com/owner/repo). Required for repository-level runners."
  type        = string
  default     = null
  validation {
    condition     = var.github_repository_url == null || can(regex("^https://github\\.com/[^/]+/[^/]+$", var.github_repository_url))
    error_message = "GitHub repository URL must be in format: https://github.com/owner/repo"
  }
}

variable "github_organization" {
  description = "GitHub organization name for organization-level runners"
  type        = string
  default     = null
  validation {
    condition     = var.github_organization == null || can(regex("^[a-zA-Z0-9][a-zA-Z0-9-]*[a-zA-Z0-9]$", var.github_organization))
    error_message = "GitHub organization name must contain only alphanumeric characters and hyphens"
  }
}

variable "github_token" {
  description = "GitHub personal access token with appropriate scope (repo for repository-level, admin:org for organization-level)"
  type        = string
  sensitive   = true
  default     = null
}

variable "github_token_secret_arn" {
  description = "ARN of AWS Secrets Manager secret containing GitHub token. Recommended over passing token directly."
  type        = string
  default     = null
  validation {
    condition     = var.github_token_secret_arn == null || can(regex("^arn:aws:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:[a-zA-Z0-9/_+=.@-]+$", var.github_token_secret_arn))
    error_message = "GitHub token secret ARN must be a valid Secrets Manager ARN"
  }
}

variable "runner_name" {
  description = "Name prefix for the runner"
  type        = string
  default     = "github-actions-runner"
}

variable "runner_count" {
  description = "Number of concurrent runners to provision"
  type        = number
  default     = 1
  validation {
    condition     = var.runner_count >= 1 && var.runner_count <= 100
    error_message = "Runner count must be between 1 and 100"
  }
}

variable "compute_type" {
  description = "CodeBuild compute type (BUILD_GENERAL1_SMALL, BUILD_GENERAL1_MEDIUM, BUILD_GENERAL1_LARGE, BUILD_GENERAL1_2XLARGE)"
  type        = string
  default     = "BUILD_GENERAL1_SMALL"
  validation {
    condition     = contains(["BUILD_GENERAL1_SMALL", "BUILD_GENERAL1_MEDIUM", "BUILD_GENERAL1_LARGE", "BUILD_GENERAL1_2XLARGE"], var.compute_type)
    error_message = "Compute type must be one of: BUILD_GENERAL1_SMALL, BUILD_GENERAL1_MEDIUM, BUILD_GENERAL1_LARGE, BUILD_GENERAL1_2XLARGE"
  }
}

variable "image" {
  description = "Docker image to use for the runner"
  type        = string
  default     = "aws/codebuild/standard:6.0"
  validation {
    condition     = length(var.image) > 0
    error_message = "Image cannot be empty"
  }
}

variable "buildspec" {
  description = "Custom buildspec content for the runner. If null, uses default buildspec."
  type        = string
  default     = null
}

variable "vpc_id" {
  description = "VPC ID where the runner will be deployed"
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs where the runner will be deployed"
  type        = list(string)
}

variable "environment_variables" {
  description = "Additional environment variables for the runner"
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to all resources"
  type        = map(string)
  default     = {}
}

variable "enable_cloudwatch_logs" {
  description = "Enable CloudWatch logging for the runner"
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Number of days to retain CloudWatch logs"
  type        = number
  default     = 30
  validation {
    condition     = var.log_retention_days >= 1 && var.log_retention_days <= 365
    error_message = "Log retention must be between 1 and 365 days"
  }
}

variable "runner_labels" {
  description = "Additional labels to apply to the GitHub Actions runner"
  type        = list(string)
  default     = []
  validation {
    condition = alltrue([
      for label in var.runner_labels : length(label) > 0 && length(label) <= 255
    ])
    error_message = "All runner labels must be between 1 and 255 characters"
  }
}

variable "runner_group" {
  description = "Runner group for organization-level runners"
  type        = string
  default     = "Default"
  validation {
    condition     = length(var.runner_group) >= 1 && length(var.runner_group) <= 255
    error_message = "Runner group must be between 1 and 255 characters"
  }
}

variable "concurrent_jobs" {
  description = "Number of concurrent jobs per runner"
  type        = number
  default     = 1
  validation {
    condition     = var.concurrent_jobs >= 1 && var.concurrent_jobs <= 10
    error_message = "Concurrent jobs must be between 1 and 10"
  }
}

variable "enable_github_oidc" {
  description = "Enable GitHub OIDC integration for tokenless authentication"
  type        = bool
  default     = false
}

variable "github_oidc_provider_url" {
  description = "GitHub OIDC provider URL. Only needed if enable_github_oidc = true"
  type        = string
  default     = "https://token.actions.githubusercontent.com"
}

variable "github_oidc_audience" {
  description = "GitHub OIDC audience. Only needed if enable_github_oidc = true"
  type        = string
  default     = "sts.amazonaws.com"
}