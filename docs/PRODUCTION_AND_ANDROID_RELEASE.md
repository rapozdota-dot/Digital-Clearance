# AWS Backend Deploy and Android Tester Releases

This repository now supports two separate delivery paths:

- `backend/` deploys the Laravel web app to `AWS App Runner + Amazon RDS MySQL`
- `mobile/` builds a signed Android APK and publishes it to GitHub Releases for testers

## AWS target architecture

- Region: `ap-southeast-1`
- Public web service: `AWS App Runner`
- Database: `Amazon RDS MySQL 8.0`
- Container registry: `Amazon ECR`
- Backend deploy trigger: GitHub Actions workflow `.github/workflows/backend-ecr-deploy.yml`
- Mobile release workflow: `.github/workflows/mobile-release.yml`

## AWS infrastructure templates

This repo now includes CloudFormation templates in:

```text
infra/aws/
```

Use them in this order:

1. deploy `infra/aws/core-infra.yaml`
2. let GitHub Actions push the first backend image to ECR
3. deploy `infra/aws/app-runner-service.yaml`
4. update `MOBILE_API_BASE_URL` to the App Runner service URL

## AWS resources created by the templates

The templates target these resource names:

- VPC: `digital-clearance-vpc`
- App Runner VPC connector: `digital-clearance-vpc-connector`
- App Runner security group: `digital-clearance-apprunner-sg`
- RDS security group: `digital-clearance-rds-sg`
- RDS instance identifier: `digital-clearance-db`
- ECR repository: `digital-clearance-backend`
- App Runner service: `digital-clearance-web`
- GitHub Actions IAM role: `GitHubActionsDigitalClearanceDeployRole`

### Networking

Create:

- `3 private subnets` across `3 Availability Zones`
- one App Runner security group with default outbound allowed
- one RDS security group that allows inbound `3306` only from the App Runner security group

The App Runner VPC connector should use the private subnets and the App Runner security group.

### RDS MySQL

Create an RDS MySQL instance with:

- engine: `MySQL 8.0`
- instance class: `db.t4g.micro`
- storage: `20 GB gp3`
- public access: `OFF`
- database name: `digital_clearance`
- username: `digital_clearance_app`

## Backend container behavior

The production container is defined in:

```text
backend/Dockerfile
```

The App Runner startup script is:

```text
backend/docker/start-apprunner.sh
```

On every container start it will:

1. `php artisan config:clear`
2. `php artisan migrate --force`
3. `php artisan db:seed --class=Database\\Seeders\\DatabaseSeeder --force`
4. start Apache in the foreground on port `8080`

The seeder is intentionally run on startup because the baseline seed path is idempotent enough for this project and the AWS target is a fresh seeded database.

Local Docker Compose now uses:

```text
backend/Dockerfile.dev
```

so production and local container concerns stay separate.

## App Runner service settings

The App Runner service template expects:

- source type: `Amazon ECR`
- image tag: `prod`
- automatic deployments: `ON`
- port: `8080`
- health check protocol: `HTTP`
- health check path: `/login`

Set these App Runner environment variables:

```text
APP_NAME=Digital Clearance
APP_ENV=production
APP_DEBUG=false
APP_URL=https://<apprunner-default-domain>
APP_KEY=<existing-app-key>
LOG_CHANNEL=stack
LOG_DEPRECATIONS_CHANNEL=null
LOG_LEVEL=warning
DB_CONNECTION=mysql
DB_HOST=<rds-endpoint>
DB_PORT=3306
DB_DATABASE=digital_clearance
DB_USERNAME=digital_clearance_app
DB_PASSWORD=<rds-password>
CACHE_STORE=file
FILESYSTEM_DISK=local
QUEUE_CONNECTION=sync
SESSION_DRIVER=file
SESSION_LIFETIME=120
CLEARANCE_CURRENT_SEMESTER=1st
CLEARANCE_CURRENT_ACADEMIC_YEAR=2025-2026
```

Use the App Runner default domain first. Do not add a custom domain in this cutover.

## GitHub Actions setup

### Backend ECR deploy

The backend workflow is:

```text
.github/workflows/backend-ecr-deploy.yml
```

Add these GitHub repository variables:

- `AWS_REGION=ap-southeast-1`
- `AWS_ROLE_TO_ASSUME=<iam-role-arn>`
- `ECR_REPOSITORY=digital-clearance-backend`

The workflow will:

1. authenticate to AWS using GitHub OIDC
2. build the backend image from `backend/Dockerfile`
3. push two ECR tags:
   - `${GITHUB_SHA}`
   - `prod`

App Runner should track the `prod` tag and auto-deploy new images.

The CloudFormation core stack also creates the GitHub OIDC deploy role so the workflow can push to ECR without long-lived AWS keys.

### Mobile release

Keep the existing workflow:

```text
.github/workflows/mobile-release.yml
```

Required GitHub secrets:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

Required GitHub repository variable:

- `MOBILE_API_BASE_URL=https://<apprunner-default-domain>/api`

## Seeded baseline accounts

The seeded AWS environment will include:

- admin username: `mis.admin`
- demo student username: `2302314`
- default password: `password`

It also seeds:

- baseline programs
- office accounts
- office designations
- one demo student profile

If this environment is shown outside your internal team, change default passwords immediately after the first successful deployment.

## Verification checklist

After the first AWS deployment:

1. App Runner service reaches `Running`
2. `/login` returns `200`
3. `/` redirects guests to `/login`
4. RDS contains all migrated tables
5. `mis.admin / password` can sign in
6. seeded programs and office accounts exist
7. the demo student `2302314` exists
8. `MOBILE_API_BASE_URL` is updated to the App Runner domain
9. the mobile release workflow publishes a working APK against the AWS backend

## Tester download link

Once the mobile workflow has run at least once on `main`, testers can use:

- Release page:
  - `https://github.com/rapozdota-dot/Digital-Clearance/releases/tag/latest-testing`
- Direct APK download:
  - `https://github.com/rapozdota-dot/Digital-Clearance/releases/download/latest-testing/digital-clearance-latest.apk`

Testers still need to download and install each new APK manually.

## Notes

- The Android package ID remains `com.digitalclearance.mobile`.
- Release builds still require the Android signing secrets already used by the current workflow.
- The mobile debug-only connection test button stays hidden in release builds unless `ENABLE_CONNECTION_TEST=true` is passed as a `--dart-define`.
