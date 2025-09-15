# GitHub OIDC Runner with Secure Authentication

This example demonstrates the most secure approach to deploying GitHub Actions runners using AWS CodeBuild with OIDC authentication.

## Security Architecture

### 🛡️ Multi-Layer Security
1. **OIDC Authentication**: Eliminates hardcoded credentials
2. **Secrets Manager**: Secure token storage with automatic rotation
3. **Least Privilege IAM**: Minimal required permissions
4. **Network Isolation**: VPC with security group controls
5. **Audit Logging**: CloudWatch logs with monitoring

## Setup Instructions

### 1. Prerequisites
- GitHub organization with OIDC enabled
- AWS account with IAM permissions
- GitHub personal access token (temporary, for initial setup)

### 2. Deploy the Infrastructure
```bash
cd examples/github-oidc
terraform init
terraform plan
terraform apply
```

### 3. Set GitHub Token Securely
```bash
# Set the GitHub token in Secrets Manager (ONE TIME SETUP)
aws secretsmanager put-secret-value \
  --secret-id $(terraform output -raw github_token_secret_arn) \
  --secret-string "ghp_your_secure_github_token_here"
```

### 4. Configure GitHub Repository
1. Go to your repository Settings → Actions → General
2. Enable "Allow GitHub Actions to create and approve pull requests"
3. Under "Fork pull request workflows", select "Require approval for first-time contributors"

### 5. Set up GitHub Actions Workflow
Copy the generated workflow file to your repository:
```bash
cp github-actions-workflow.yml .github/workflows/secure-ci.yml
```

## Security Features

### OIDC Authentication
- **No hardcoded credentials** in GitHub Actions workflows
- **Temporary credentials** with automatic expiration
- **Repository-specific access** control
- **Audit trail** for all authentication attempts

### Secrets Management
- **Encrypted storage** using AWS KMS
- **Automatic rotation** capability
- **Access logging** and monitoring
- **Fine-grained access** policies

### Network Security
- **VPC isolation** with private subnets
- **Security group** controls
- **VPC endpoints** for private communication
- **Egress filtering** for outbound traffic

### IAM Security
- **Least privilege** policies
- **Resource-specific** permissions
- **Condition-based** access
- **Explicit deny** statements for sensitive services

## Usage Examples

### Secure Workflow with OIDC
```yaml
name: Secure CI/CD with OIDC
on: [push, pull_request]

permissions:
  contents: read
  id-token: write

jobs:
  secure-build:
    runs-on: [self-hosted, linux, x64, production]
    
    steps:
      - name: Configure AWS Credentials
        uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.OIDC_ROLE_ARN }}
          aws-region: us-east-1
      
      - name: Get GitHub Token
        run: |
          GITHUB_TOKEN=$(aws secretsmanager get-secret-value \
            --secret-id ${{ vars.GITHUB_TOKEN_SECRET_ARN }} \
            --query SecretString --output text)
          echo "GITHUB_TOKEN=$GITHUB_TOKEN" >> $GITHUB_ENV
      
      - name: Run secure build
        run: echo "Building with OIDC authentication"
```

### Multi-Environment Deployment
```yaml
jobs:
  test:
    runs-on: [self-hosted, linux, x64]
    environment: staging
    steps:
      - name: Deploy to staging
        run: ./deploy-staging.sh
  
  production:
    runs-on: [self-hosted, linux, x64, production]
    environment: production
    needs: test
    if: github.ref == 'refs/heads/main'
    steps:
      - name: Deploy to production
        run: ./deploy-production.sh
```

## Best Practices

### 1. Token Management
- **Rotate tokens regularly** (every 90 days)
- **Use fine-grained tokens** with minimal scopes
- **Monitor token usage** and revoke suspicious activity
- **Never commit tokens** to version control

### 2. OIDC Configuration
- **Restrict OIDC trust** to specific repositories
- **Use short-lived sessions** (default 1 hour)
- **Implement branch protection** for main branch
- **Monitor OIDC usage** in CloudTrail

### 3. Network Security
- **Use private subnets** for runners
- **Implement VPC endpoints** for AWS services
- **Restrict egress traffic** to required destinations
- **Monitor network access** with VPC Flow Logs

### 4. Monitoring and Alerting
- **Set up CloudWatch alarms** for build failures
- **Monitor OIDC usage** with CloudTrail
- **Track token usage** patterns
- **Implement alerting** for suspicious activity

## Troubleshooting

### OIDC Authentication Issues
```bash
# Check OIDC provider
aws iam list-open-id-connect-providers

# Verify OIDC role
aws iam get-role --role-name your-oidc-role-name

# Test OIDC trust policy
aws iam simulate-principal-policy \
  --policy-source-arn your-oidc-role-arn \
  --action-names "sts:AssumeRoleWithWebIdentity"
```

### Secrets Manager Issues
```bash
# Check secret exists
aws secretsmanager describe-secret --secret-id your-secret-arn

# Test secret access
aws secretsmanager get-secret-value --secret-id your-secret-arn

# Check secret policy
aws secretsmanager get-resource-policy --secret-id your-secret-arn
```

### Build Failures
```bash
# Check CloudWatch logs
aws logs tail /aws/codebuild/your-runner-name --follow

# Verify CodeBuild project
aws codebuild batch-get-projects --names your-runner-name

# Check runner registration
aws logs filter-log-events \
  --log-group-name /aws/codebuild/your-runner-name \
  --filter-pattern "ERROR|FAILED"
```

## Cost Optimization

### OIDC Benefits
- **No persistent credentials** to manage
- **Automatic credential rotation**
- **Reduced secret management overhead**
- **Improved audit capabilities**

### Monitoring Costs
- **Set up billing alerts** for unexpected usage
- **Monitor CodeBuild usage** patterns
- **Optimize compute types** based on workload
- **Use build caching** where appropriate

## Migration from PAT Tokens

### Step 1: Deploy OIDC Infrastructure
```bash
# Deploy OIDC-enabled runner
terraform apply -target=module.github_oidc_runner

# Set GitHub token in Secrets Manager
aws secretsmanager put-secret-value \
  --secret-id $(terraform output -raw github_token_secret_arn) \
  --secret-string "your-github-token"
```

### Step 2: Update Workflows
Replace hardcoded tokens with OIDC authentication:
```yaml
# OLD (insecure)
env:
  GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}

# NEW (secure)
permissions:
  id-token: write
steps:
  - name: Configure AWS Credentials
    uses: aws-actions/configure-aws-credentials@v4
    with:
      role-to-assume: ${{ vars.OIDC_ROLE_ARN }}
      aws-region: us-east-1
```

### Step 3: Remove PAT Tokens
- **Revoke old PAT tokens** in GitHub settings
- **Update repository secrets**
- **Remove hardcoded credentials** from workflows
- **Update CI/CD documentation**

## Security Checklist

- [ ] Enable OIDC authentication
- [ ] Configure least privilege IAM policies
- [ ] Set up Secrets Manager for token storage
- [ ] Implement network security controls
- [ ] Enable CloudWatch logging and monitoring
- [ ] Set up security alerts and notifications
- [ ] Regular security reviews and audits
- [ ] Document security procedures and runbooks

This OIDC approach represents the current best practice for GitHub Actions security, eliminating the need for persistent credentials while maintaining strong security controls.