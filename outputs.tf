output "codebuild_project_name" {
  description = "Name of the CodeBuild project"
  value       = aws_codebuild_project.github_runner.name
}

output "codebuild_project_arn" {
  description = "ARN of the CodeBuild project"
  value       = aws_codebuild_project.github_runner.arn
}

output "iam_role_arn" {
  description = "ARN of the IAM role for the CodeBuild project"
  value       = aws_iam_role.codebuild_role.arn
}

output "security_group_id" {
  description = "ID of the security group for the runner"
  value       = aws_security_group.runner_sg.id
}

output "github_oidc_role_arn" {
  description = "ARN of the GitHub OIDC role (if OIDC is enabled)"
  value       = var.enable_github_oidc ? aws_iam_role.github_oidc_role[0].arn : null
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider (if OIDC is enabled)"
  value       = var.enable_github_oidc ? aws_iam_openid_connect_provider.github[0].arn : null
}