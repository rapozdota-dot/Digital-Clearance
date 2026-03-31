# AWS App Runner + RDS Stack

This folder contains the AWS infrastructure templates for the backend deployment.

## Files

- `core-infra.yaml`
  - VPC
  - 3 private subnets
  - App Runner security group
  - RDS security group
  - RDS MySQL instance
  - ECR repository
  - App Runner VPC connector
  - App Runner ECR access role
  - GitHub OIDC deploy role
- `app-runner-service.yaml`
  - App Runner service wired to the `prod` image tag in ECR

## Recommended deployment order

1. Deploy `core-infra.yaml`
2. Set GitHub repo variables from the core stack outputs:
   - `AWS_REGION=ap-southeast-1`
   - `AWS_ROLE_TO_ASSUME=<GitHubActionsRoleArn output>`
   - `ECR_REPOSITORY=digital-clearance-backend`
3. Push or merge to `main` so `.github/workflows/backend-ecr-deploy.yml` publishes the first `prod` image
4. Deploy `app-runner-service.yaml`
5. Copy the `ServiceUrl` output
6. Update GitHub repo variable:
   - `MOBILE_API_BASE_URL=https://<service-url>/api`
7. Re-run the mobile release workflow so tester APKs point at AWS

## Core stack example

```bash
aws cloudformation deploy \
  --stack-name digital-clearance-core \
  --template-file infra/aws/core-infra.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --parameter-overrides \
    GitHubOwner=rapozdota-dot \
    GitHubRepository=Digital-Clearance \
    DbPassword='change-me-now'
```

## App Runner service stack example

Use the outputs from the core stack for the connector ARN, access role ARN, and RDS endpoint.

```bash
aws cloudformation deploy \
  --stack-name digital-clearance-service \
  --template-file infra/aws/app-runner-service.yaml \
  --capabilities CAPABILITY_NAMED_IAM \
  --parameter-overrides \
    AppRunnerVpcConnectorArn='arn:aws:apprunner:...' \
    AppRunnerEcrAccessRoleArn='arn:aws:iam::123456789012:role/digital-clearance-apprunner-ecr-access' \
    DbHost='digital-clearance-db.abcdefghijkl.ap-southeast-1.rds.amazonaws.com' \
    DbPassword='change-me-now' \
    AppKey='base64:replace-me' \
    AppUrl='https://placeholder.invalid'
```

After the first successful deploy, update the same stack and set `AppUrl` to the actual `ServiceUrl` output from App Runner.
