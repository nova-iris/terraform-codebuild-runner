data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

locals {
  is_organization_runner = var.github_organization != null
  github_target_url      = local.is_organization_runner ? "https://github.com/${var.github_organization}" : var.github_repository_url

  default_labels = ["self-hosted", "linux", "x64"]
  all_labels     = concat(local.default_labels, var.runner_labels)

  github_token_value = var.github_token_secret_arn != null ? null : var.github_token

  default_buildspec = <<-EOT
    version: 0.2
    
    phases:
      install:
        runtime-versions:
          nodejs: 16
        commands:
          - echo "Installing GitHub Actions runner..."
          - curl -o actions-runner-linux-x64-2.293.0.tar.gz -L https://github.com/actions/runner/releases/download/v2.293.0/actions-runner-linux-x64-2.293.0.tar.gz
          - tar xzf ./actions-runner-linux-x64-2.293.0.tar.gz
          - ./config.sh --url $GITHUB_TARGET_URL --token $GITHUB_TOKEN --name $RUNNER_NAME --labels "${join(",", local.all_labels)}" --replace ${local.is_organization_runner ? "--runnergroup ${var.runner_group}" : ""}
      build:
        commands:
          - echo "Starting GitHub Actions runner..."
          - ./run.sh --once
    EOT

  final_buildspec = var.buildspec != null ? var.buildspec : local.default_buildspec
}

# IAM Role for CodeBuild Project
resource "aws_iam_role" "codebuild_role" {
  name = "${var.runner_name}-codebuild-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "codebuild.amazonaws.com"
        }
      }
    ]
  })

  tags = var.tags
}

# IAM Policy for CodeBuild Project with least privilege
resource "aws_iam_role_policy" "codebuild_policy" {
  name = "${var.runner_name}-codebuild-policy"
  role = aws_iam_role.codebuild_role.name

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
        Resource = [
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/codebuild/${var.runner_name}:*",
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/codebuild/${var.runner_name}",
          "arn:aws:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/codebuild/${var.runner_name}:log-stream:*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:CreateNetworkInterface",
          "ec2:DescribeNetworkInterfaces",
          "ec2:DeleteNetworkInterface"
        ]
        Resource = "*"
        Condition = {
          StringEquals = {
            "aws:RequestedRegion" = data.aws_region.current.name
          }
        }
      },
      {
        Effect = "Allow"
        Action = [
          "ec2:DescribeSubnets",
          "ec2:DescribeSecurityGroups",
          "ec2:DescribeVpcs"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:GetObjectVersion",
          "s3:GetBucketAcl",
          "s3:PutObjectAcl"
        ]
        Resource = "arn:aws:s3:::aws-codebuild-${data.aws_region.current.name}-*"
      },
      {
        Effect = "Allow"
        Action = [
          "codebuild:CreateReportGroup",
          "codebuild:CreateReport",
          "codebuild:UpdateReport",
          "codebuild:BatchPutTestCases",
          "codebuild:BatchPutCodeCoverage"
        ]
        Resource = "arn:aws:codebuild:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:report-group/${var.runner_name}-*"
      },
      {
        Effect = "Deny"
        Action = [
          "iam:*",
          "organizations:*",
          "account:*"
        ]
        Resource = "*"
      }
    ]
  })
}

# Add Secrets Manager access if GitHub token is stored there
resource "aws_iam_role_policy" "secrets_manager_policy" {
  count = var.github_token_secret_arn != null ? 1 : 0
  name  = "${var.runner_name}-secrets-manager-policy"
  role  = aws_iam_role.codebuild_role.name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = var.github_token_secret_arn
      }
    ]
  })
}

# Security Group for CodeBuild Runner
resource "aws_security_group" "runner_sg" {
  name        = "${var.runner_name}-sg"
  description = "Security group for GitHub Actions runner"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = var.tags
}

# CodeBuild Project for GitHub Actions Runner
resource "aws_codebuild_project" "github_runner" {
  name          = var.runner_name
  description   = "GitHub Actions self-hosted runner using AWS CodeBuild"
  service_role  = aws_iam_role.codebuild_role.arn
  build_timeout = 60

  artifacts {
    type = "NO_ARTIFACTS"
  }

  environment {
    compute_type                = var.compute_type
    image                       = var.image
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = true

    environment_variable {
      name  = "GITHUB_TARGET_URL"
      value = local.github_target_url
    }

    environment_variable {
      name  = "GITHUB_TOKEN"
      value = var.github_token_secret_arn != null ? var.github_token_secret_arn : var.github_token
      type  = var.github_token_secret_arn != null ? "SECRETS_MANAGER" : "PLAINTEXT"
    }

    environment_variable {
      name  = "RUNNER_NAME"
      value = var.runner_name
    }

    environment_variable {
      name  = "IS_ORGANIZATION_RUNNER"
      value = local.is_organization_runner ? "true" : "false"
    }

    environment_variable {
      name  = "RUNNER_LABELS"
      value = join(",", local.all_labels)
    }

    environment_variable {
      name  = "RUNNER_GROUP"
      value = var.runner_group
    }

    environment_variable {
      name  = "CONCURRENT_JOBS"
      value = var.concurrent_jobs
    }

    dynamic "environment_variable" {
      for_each = var.environment_variables
      content {
        name  = environment_variable.key
        value = environment_variable.value
      }
    }
  }

  source {
    type      = "NO_SOURCE"
    buildspec = local.final_buildspec
  }

  vpc_config {
    vpc_id             = var.vpc_id
    subnets            = var.subnet_ids
    security_group_ids = [aws_security_group.runner_sg.id]
  }

  dynamic "logs_config" {
    for_each = var.enable_cloudwatch_logs ? [1] : []
    content {
      cloudwatch_logs {
        group_name  = "/aws/codebuild/${var.runner_name}"
        stream_name = "build-logs"
      }
    }
  }

  tags = var.tags
}

# GitHub OIDC Provider for tokenless authentication
resource "aws_iam_openid_connect_provider" "github" {
  count           = var.enable_github_oidc ? 1 : 0
  url             = var.github_oidc_provider_url
  client_id_list  = [var.github_oidc_audience]
  thumbprint_list = ["6938fd4d98bab03faadb97b34396831e3780aea1"]

  tags = var.tags
}

# IAM Role for GitHub OIDC Trust
resource "aws_iam_role" "github_oidc_role" {
  count = var.enable_github_oidc ? 1 : 0
  name  = "${var.runner_name}-github-oidc-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = aws_iam_openid_connect_provider.github[0].arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "${replace(var.github_oidc_provider_url, "https://", "")}:sub" = "repo:${local.is_organization_runner ? "${var.github_organization}/*" : replace(var.github_repository_url, "https://github.com/", "")}:ref:refs/heads/main"
          }
        }
      }
    ]
  })

  tags = var.tags
}

# IAM Policy for GitHub OIDC Role to generate GitHub tokens
resource "aws_iam_role_policy" "github_oidc_policy" {
  count = var.enable_github_oidc ? 1 : 0
  name  = "${var.runner_name}-github-oidc-policy"
  role  = aws_iam_role.github_oidc_role[0].name

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "secretsmanager:GetSecretValue"
        ]
        Resource = var.github_token_secret_arn != null ? var.github_token_secret_arn : "*"
      }
    ]
  })
}

# CloudWatch Log Group for runner logs
resource "aws_cloudwatch_log_group" "runner_logs" {
  count             = var.enable_cloudwatch_logs ? 1 : 0
  name              = "/aws/codebuild/${var.runner_name}"
  retention_in_days = var.log_retention_days

  tags = var.tags
}

# CloudWatch Dashboard for monitoring
resource "aws_cloudwatch_dashboard" "runner_dashboard" {
  dashboard_name = "${var.runner_name}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type   = "metric"
        x      = 0
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/CodeBuild", "Builds", "ProjectName", var.runner_name]
          ]
          period = 300
          stat   = "Sum"
          region = data.aws_region.current.name
          title  = "Build Count"
        }
      },
      {
        type   = "metric"
        x      = 12
        y      = 0
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/CodeBuild", "Duration", "ProjectName", var.runner_name]
          ]
          period = 300
          stat   = "Average"
          region = data.aws_region.current.name
          title  = "Build Duration"
        }
      },
      {
        type   = "metric"
        x      = 0
        y      = 6
        width  = 12
        height = 6
        properties = {
          metrics = [
            ["AWS/CodeBuild", "SucceededBuilds", "ProjectName", var.runner_name],
            ["AWS/CodeBuild", "FailedBuilds", "ProjectName", var.runner_name]
          ]
          period = 300
          stat   = "Sum"
          region = data.aws_region.current.name
          title  = "Build Status"
        }
      },
      {
        type   = "log"
        x      = 12
        y      = 6
        width  = 12
        height = 6
        properties = {
          query  = "SOURCE '/aws/codebuild/${var.runner_name}' | fields @timestamp, @message | sort @timestamp desc"
          region = data.aws_region.current.name
          title  = "Runner Logs"
        }
      }
    ]
  })
}

# CloudWatch Alarms for monitoring
resource "aws_cloudwatch_metric_alarm" "build_failure_alarm" {
  alarm_name          = "${var.runner_name}-build-failure-alarm"
  alarm_description   = "Alarm when builds fail in the CodeBuild project"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "FailedBuilds"
  namespace           = "AWS/CodeBuild"
  period              = 300
  statistic           = "Sum"
  threshold           = 1
  alarm_actions       = []

  dimensions = {
    ProjectName = var.runner_name
  }

  tags = var.tags
}