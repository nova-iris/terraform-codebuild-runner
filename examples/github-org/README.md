# GitHub Organization Runner Example

This example demonstrates how to deploy a GitHub Actions self-hosted runner for an entire organization using AWS CodeBuild with secure token management.

## Prerequisites

- AWS credentials configured
- GitHub personal access token with `admin:org` scope
- Terraform installed
- Organization-level runner access in GitHub

## Usage

1. Update the `github_organization` and `secret_string` values in `main.tf`
2. Initialize Terraform:
   ```bash
   terraform init
   ```
3. Apply the configuration:
   ```bash
   terraform apply
   ```

## Security Features

- **Token Management**: GitHub token stored in AWS Secrets Manager
- **Least Privilege**: IAM roles with minimal required permissions
- **Network Security**: Security group with proper egress rules
- **Logging**: CloudWatch logs with configurable retention

## Configuration

- **Runner Type**: Organization-level runner
- **Instance Type**: BUILD_GENERAL1_LARGE (equivalent to 8 vCPU, 16 GB RAM)
- **Runner Count**: 3 concurrent runners
- **Runner Group**: Production
- **Labels**: self-hosted, linux, x64, production, high-memory
- **Network**: Uses default VPC and subnets
- **Logging**: CloudWatch logs enabled with 7-day retention

## Environment Variables

The runner includes these environment variables:
- NODE_VERSION: 18
- PYTHON_VERSION: 3.9
- DOCKER_VERSION: 20.10
- AWS_DEFAULT_REGION: us-east-1

## Outputs

After deployment, you'll get:
- CodeBuild project name and ARN
- IAM role ARN
- Security group ID
- Secrets Manager secret ARN

## GitHub Actions Usage

Once deployed, any repository in your organization can use the runner:

```yaml
jobs:
  build:
    runs-on: [self-hosted, production]
    steps:
      - uses: actions/checkout@v3
      - name: Run on organization runner
        run: echo "Hello from organization runner!"
```

## Runner Management

- Runners are automatically registered with your GitHub organization
- Runners can be managed through GitHub organization settings
- Runner scaling is handled by CodeBuild based on job queue