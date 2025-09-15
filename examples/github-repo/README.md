# GitHub Repository Runner Example

This example demonstrates how to deploy a GitHub Actions self-hosted runner for a specific repository using AWS CodeBuild.

## Prerequisites

- AWS credentials configured
- GitHub personal access token with `repo` scope
- Terraform installed

## Usage

1. Update the `github_repository_url` and `github_token` values in `main.tf`
2. Initialize Terraform:
   ```bash
   terraform init
   ```
3. Apply the configuration:
   ```bash
   terraform apply
   ```

## Configuration

- **Runner Type**: Repository-level runner
- **Instance Type**: BUILD_GENERAL1_MEDIUM (equivalent to 4 vCPU, 8 GB RAM)
- **Runner Count**: 2 concurrent runners
- **Labels**: self-hosted, linux, x64, my-custom-label
- **Network**: Uses default VPC and subnets
- **Logging**: CloudWatch logs enabled with 30-day retention

## Outputs

After deployment, you'll get:
- CodeBuild project name and ARN
- IAM role ARN
- Security group ID

## GitHub Actions Usage

Once deployed, you can use the runner in your GitHub Actions workflows:

```yaml
jobs:
  build:
    runs-on: [self-hosted, my-custom-label]
    steps:
      - uses: actions/checkout@v3
      - name: Run on self-hosted runner
        run: echo "Hello from self-hosted runner!"
```