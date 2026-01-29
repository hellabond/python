# AWS EC2 Jenkins Setup Guide with Docker

Complete guide to set up Jenkins with Docker on AWS EC2 for Python automation CI/CD pipeline.

---

## Table of Contents
1. [Prerequisites](#prerequisites)
2. [Step 1: Launch AWS EC2 Instance](#step-1-launch-aws-ec2-instance)
3. [Step 2: Configure Security Groups](#step-2-configure-security-groups)
4. [Step 3: Install Jenkins & Docker](#step-3-install-jenkins--docker)
5. [Step 4: Configure Jenkins](#step-4-configure-jenkins)
6. [Step 5: Set Up Pipeline](#step-5-set-up-pipeline)
7. [Step 6: Configure AWS ECR](#step-6-configure-aws-ecr)
8. [Step 7: Run First Build](#step-7-run-first-build)
9. [Troubleshooting](#troubleshooting)

---

## Prerequisites

- AWS Account with appropriate permissions
- SSH client (PuTTY for Windows, Terminal for Mac/Linux)
- GitHub repository with your Python project
- AWS EC2 key pair created and downloaded

---

## Step 1: Launch AWS EC2 Instance

### 1.1 Create EC2 Instance

1. Go to **AWS Console** → **EC2** → **Instances**
2. Click **Launch Instance**
3. Choose **Amazon Linux 2** or **Ubuntu 20.04 LTS** (free tier eligible)

### 1.2 Configure Instance Details

**Instance Type:** `t2.medium` or larger (t2.small for testing)
- 2 vCPU
- 4 GB RAM (minimum)
- At least 20 GB SSD storage

**Configuration:**
```
Instance Type: t2.medium
vCPU: 2
Memory: 4 GB
Storage: 20 GB (gp3)
```

### 1.3 Assign IAM Role

Create an IAM role with the following policies:
- `AmazonEC2ContainerRegistryPushFull` (for ECR push)
- `AmazonEC2ContainerRegistryReadOnly` (for ECR pull)
- Custom policy for S3 if needed

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchGetImage",
        "ecr:PutImage",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload",
        "ecr:GetAuthorizationToken"
      ],
      "Resource": "*"
    }
  ]
}
```

### 1.4 Tag Instance

Add tags for easier management:
```
Name: jenkins-server
Environment: production
Project: python-automation
```

### 1.5 Select/Create Security Group

Don't forget the security group step!

---

## Step 2: Configure Security Groups

### 2.1 Inbound Rules

Add these inbound rules:

| Type | Protocol | Port | Source |
|------|----------|------|--------|
| SSH | TCP | 22 | Your IP (or 0.0.0.0/0 for testing only) |
| HTTP | TCP | 8080 | 0.0.0.0/0 (Jenkins UI) |
| HTTPS | TCP | 8443 | 0.0.0.0/0 (Optional) |
| Custom TCP | TCP | 50000 | 0.0.0.0/0 (Jenkins Agent) |

### 2.2 Outbound Rules

Keep default (allow all outbound traffic)

### 2.3 Security Group Example

```bash
# Using AWS CLI
aws ec2 authorize-security-group-ingress \
    --group-id sg-xxxxxxxx \
    --protocol tcp \
    --port 22 \
    --cidr YOUR_IP/32

aws ec2 authorize-security-group-ingress \
    --group-id sg-xxxxxxxx \
    --protocol tcp \
    --port 8080 \
    --cidr 0.0.0.0/0
```

---

## Step 3: Install Jenkins & Docker

### 3.1 Connect to EC2 Instance

```bash
# Using SSH
ssh -i your-key.pem ec2-user@your-instance-ip  # Amazon Linux
ssh -i your-key.pem ubuntu@your-instance-ip     # Ubuntu
```

### 3.2 Download and Run Setup Script

```bash
# Download the setup script
curl -O https://your-repo/setup-ec2-jenkins.sh

# Make it executable
chmod +x setup-ec2-jenkins.sh

# Run the script
./setup-ec2-jenkins.sh
```

### 3.3 Manual Setup (Alternative)

If you prefer manual setup:

```bash
# Update system
sudo yum update -y

# Install Java
sudo amazon-linux-extras install java-11-openjdk java-11-openjdk-devel -y

# Install Docker
sudo amazon-linux-extras install docker -y

# Add user to docker group
sudo usermod -aG docker ec2-user
newgrp docker

# Start Docker
sudo systemctl start docker
sudo systemctl enable docker

# Install Docker Compose
sudo curl -L https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m) -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Run Jenkins
docker run -d \
    --name jenkins-master \
    --restart unless-stopped \
    -p 8080:8080 \
    -p 50000:50000 \
    -v jenkins_home:/var/jenkins_home \
    -v /var/run/docker.sock:/var/run/docker.sock \
    jenkins/jenkins:lts-jdk11

# Get initial password
docker exec jenkins-master cat /var/jenkins_home/secrets/initialAdminPassword
```

---

## Step 4: Configure Jenkins

### 4.1 Access Jenkins UI

1. Open browser: `http://your-instance-ip:8080`
2. Enter initial admin password (from setup script)
3. Select **Install suggested plugins**

### 4.2 Create Admin User

1. Fill in admin username, password, full name, email
2. Click **Save and Continue**

### 4.3 Configure System

1. Go to **Manage Jenkins** → **Configure System**
2. Set **Jenkins URL**: `http://your-instance-ip:8080`

### 4.4 Install Required Plugins

Go to **Manage Jenkins** → **Manage Plugins**

**Available Plugins to Install:**

- Docker
- Docker Pipeline
- GitHub
- GitHub Integration
- Pipeline
- AWS CodePipeline
- CloudBees Docker Build and Publish
- Email Extension Plugin

**Installation Steps:**
1. Search for plugin
2. Click checkbox
3. Click **Install without restart**

### 4.5 Configure Docker

1. Go to **Manage Jenkins** → **Configure System**
2. Find **Docker** section
3. Add Docker cloud:
   - Click **Add a new cloud** → **Docker**
   - Docker URL: `unix:///var/run/docker.sock`
   - Test connection

---

## Step 5: Set Up Pipeline

### 5.1 Create New Pipeline Job

1. Click **New Item**
2. Enter job name: `python-automation-pipeline`
3. Select **Pipeline**
4. Click **OK**

### 5.2 Configure Pipeline

**Pipeline section:**

```
Definition: Pipeline script from SCM
SCM: Git
Repository URL: https://github.com/your-username/python-automation.git
Branch: */main
Script Path: Jenkinsfile
```

### 5.3 Build Triggers

**Build Triggers:**
- Check: **GitHub hook trigger for GITScm polling**
- Check: **Poll SCM** (Optional backup)
  - Schedule: `H/15 * * * *` (every 15 minutes)

### 5.4 Advanced Options

**Advanced Project Options:**
- Discard old builds: Keep last 10
- Timeout: 1 hour

---

## Step 6: Configure AWS ECR

### 6.1 Create ECR Repository

```bash
# Using AWS CLI
aws ecr create-repository \
    --repository-name python-automation \
    --region us-east-1

# Output will show repository URI:
# XXXXXXXXXX.dkr.ecr.us-east-1.amazonaws.com/python-automation
```

### 6.2 Configure Jenkins Credentials

1. Go to **Manage Jenkins** → **Manage Credentials**
2. Click **(global)** under Stores scoped to Jenkins
3. Click **Add Credentials**

**For AWS ECR:**
- Kind: **AWS Credentials**
- ID: `aws-ecr-credentials`
- Access Key ID: (from IAM user)
- Secret Access Key: (from IAM user)
- Click **Create**

**For GitHub (if private repo):**
- Kind: **Username with password** or **SSH Key**
- Username: your-github-username
- Password/SSH: your-github-token
- ID: `github-credentials`

### 6.3 Update Jenkinsfile

Update your `Jenkinsfile` with ECR registry URL:

```groovy
environment {
    AWS_REGION = 'us-east-1'
    ECR_REGISTRY = 'XXXXXXXXXX.dkr.ecr.us-east-1.amazonaws.com'
    IMAGE_NAME = 'python-automation'
    IMAGE_TAG = "${BUILD_NUMBER}"
}
```

---

## Step 7: Run First Build

### 7.1 Manual Trigger

1. Go to your pipeline job
2. Click **Build Now**
3. Monitor build progress in **Console Output**

### 7.2 Verify Build

```bash
# SSH into EC2
ssh -i your-key.pem ec2-user@your-instance-ip

# Check Docker images
docker images | grep python-automation

# Check containers
docker ps -a
```

### 7.3 Verify ECR Push

```bash
# List images in ECR
aws ecr describe-images \
    --repository-name python-automation \
    --region us-east-1
```

---

## Troubleshooting

### Jenkins Won't Start

```bash
# Check logs
docker logs -f jenkins-master

# Restart Jenkins
docker restart jenkins-master

# Check disk space
df -h

# Check Docker daemon
docker ps
```

### Docker Permission Denied

```bash
# Add Jenkins user to docker group
sudo usermod -aG docker jenkins

# Restart Jenkins
docker restart jenkins-master
```

### ECR Login Failed

```bash
# Verify AWS credentials
aws configure

# Check IAM permissions
aws iam get-user

# Manual ECR login
aws ecr get-login-password --region us-east-1 | \
    docker login --username AWS --password-stdin XXXXXXXXXX.dkr.ecr.us-east-1.amazonaws.com
```

### Build Fails with "Jenkinsfile not found"

```bash
# Verify Jenkinsfile exists in repo
git ls-remote --heads https://your-repo.git

# Check GitHub integration
# Manage Jenkins → Configure System → GitHub
```

### High Memory Usage

```bash
# Check memory
free -h

# Increase swap (if needed)
sudo dd if=/dev/zero of=/swapfile bs=1G count=4
sudo chmod 600 /swapfile
sudo mkswap /swapfile
sudo swapon /swapfile
```

### Cannot Connect to Docker Daemon

```bash
# Start Docker daemon
sudo systemctl start docker

# Enable auto-start
sudo systemctl enable docker

# Check socket
ls -la /var/run/docker.sock
```

---

## Maintenance

### Regular Tasks

```bash
# Clean up old Jenkins builds
docker exec jenkins-master rm -rf /var/jenkins_home/jobs/*/builds/*

# Clean up Docker images
docker image prune -a

# Clean up Docker volumes
docker volume prune

# Backup Jenkins home
docker exec jenkins-master tar czf jenkins-backup.tar.gz /var/jenkins_home
docker cp jenkins-master:/jenkins-backup.tar.gz ~/jenkins-backup-$(date +%Y%m%d).tar.gz
```

### Monitoring

```bash
# Monitor resource usage
docker stats jenkins-master

# View recent logs
docker logs --tail 100 jenkins-master

# List all jobs
docker exec jenkins-master curl -s http://localhost:8080/api/json | jq '.jobs[] | .name'
```

---

## Security Best Practices

1. **Restrict Security Group**: Only allow SSH from your IP
2. **Enable HTTPS**: Use AWS Certificate Manager
3. **Enable Jenkins Security**: Manage Jenkins → Configure Global Security
4. **Rotate Credentials**: Regularly update AWS IAM keys
5. **Backup Regularly**: Backup Jenkins home directory
6. **Monitor Logs**: Set up CloudWatch logs
7. **Keep Updated**: Regularly update Jenkins and plugins

---

## Next Steps

1. Set up GitHub webhooks for automatic builds
2. Configure email notifications
3. Set up Slack integration for alerts
4. Implement blue/green deployments
5. Set up automated testing
6. Create monitoring dashboard
7. Implement backup strategy

---

## Support & Resources

- [Jenkins Documentation](https://www.jenkins.io/doc/)
- [Docker Documentation](https://docs.docker.com/)
- [AWS ECR Documentation](https://docs.aws.amazon.com/ecr/)
- [Pipeline Syntax](https://your-jenkins:8080/pipeline-syntax/)
