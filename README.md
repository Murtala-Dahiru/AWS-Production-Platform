# Production AWS Application Platform

A production-ready AWS infrastructure for deploying containerized applications with high availability, auto-scaling, and CI/CD automation.

## Architecture Overview

This project implements a three-tier architecture on AWS:

**Network Layer:**
- VPC with public and private subnets across 2 availability zones
- NAT Gateway for private subnet internet access
- Internet Gateway for public subnet access
- Route tables with proper traffic routing

**Application Layer:**
- Application Load Balancer in public subnets (handles SSL termination)
- ECS Fargate tasks in private subnets (auto-scaling based on CPU/memory)
- ECR for Docker image storage
- CloudWatch for centralized logging

**Data Layer:**
- RDS PostgreSQL in private subnets (Multi-AZ for production)
- Automated backups with 7-day retention
- Secrets Manager for credential rotation

## Security Features

- **Network isolation**: Private subnets for application and database
- **Least privilege IAM**: Separate roles for task execution and application runtime
- **Encryption**: RDS encrypted at rest, all traffic over HTTPS
- **Security groups**: Restrictive rules (ALB → ECS → RDS only)
- **Secrets management**: No hardcoded credentials

## Prerequisites

- AWS CLI configured with appropriate credentials
- Terraform >= 1.0
- Docker installed locally
- GitHub repository with secrets configured

## Deployment

### 1. Create Terraform Backend
```bash
aws s3api create-bucket --bucket my-terraform-state-bucket-12345 --region us-east-1
aws s3api put-bucket-versioning --bucket my-terraform-state-bucket-12345 --versioning-configuration Status=Enabled
aws dynamodb create-table --table-name terraform-state-lock --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --billing-mode PAY_PER_REQUEST --region us-east-1
```

### 2. Deploy Infrastructure
```bash
cd terraform
terraform init
terraform plan -var-file=environments/prod/terraform.tfvars
terraform apply -var-file=environments/prod/terraform.tfvars
```

### 3. Build and Push Initial Image
```bash
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $(terraform output -raw ecr_repository_url)
cd ../app
docker build -t $(terraform output -raw ecr_repository_url):latest .
docker push $(terraform output -raw ecr_repository_url):latest
```

### 4. Configure GitHub Secrets

Add these secrets to your GitHub repository:
- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`

### 5. Deploy via CI/CD

Push to `main` branch to trigger automated deployment.

## Accessing the Application
```bash
# Get ALB DNS name
cd terraform
terraform output alb_dns_name

# Test the endpoint
curl http://<ALB_DNS_NAME>/
curl http://<ALB_DNS_NAME>/health
```

## Monitoring
```bash
# View ECS service status
aws ecs describe-services --cluster my-app-cluster --services my-app-service

# View application logs
aws logs tail /ecs/my-app --follow

# View RDS metrics
aws cloudwatch get-metric-statistics --namespace AWS/RDS --metric-name DatabaseConnections --dimensions Name=DBInstanceIdentifier,Value=my-app-db --start-time 2024-01-01T00:00:00Z --end-time 2024-01-01T23:59:59Z --period 3600 --statistics Average
```

## Scaling
```bash
# Update desired task count
aws ecs update-service --cluster my-app-cluster --service my-app-service --desired-count 4

# Or update terraform/environments/prod/terraform.tfvars and re-apply
```

## Destroying Resources
```bash
cd terraform
terraform destroy -var-file=environments/prod/terraform.tfvars
```

**Important**: Ensure RDS snapshots are taken before destroying if you need data retention.

## Cost Optimization

- **Dev environments**: Set `db_multi_az = false`, `desired_count = 1`
- **Production**: Enable Multi-AZ, increase task count for redundancy
- **Auto-scaling**: Add ECS Application Auto Scaling for dynamic task count

## Troubleshooting

**ECS tasks failing to start:**
```bash
# Check task logs
aws logs tail /ecs/my-app --follow

# Check task definition
aws ecs describe-task-definition --task-definition my-app
```

**Database connection issues:**
- Verify security group rules allow ECS → RDS on port 5432
- Check Secrets Manager contains valid password
- Ensure RDS is in available state

**ALB health checks failing:**
- Verify application exposes `/health` endpoint
- Check ECS task security group allows traffic from ALB
- Review CloudWatch logs for application errors