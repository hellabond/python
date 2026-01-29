# Jenkins & Docker Setup on AWS EC2 - Quick Reference

Complete setup guide for running your Python automation project in Jenkins with Docker on AWS EC2.

---

## 🚀 Quick Start (5 Minutes)

### 1. Launch EC2 Instance
```bash
# AWS Console → EC2 → Launch Instance
# - OS: Amazon Linux 2 (free tier)
# - Type: t2.medium
# - Storage: 20GB
# - Add tags: Name=jenkins-server, Environment=prod
```

### 2. Configure Security Group
```bash
# Add inbound rules:
# SSH (22) - Your IP
# HTTP (8080) - 0.0.0.0/0
# Custom TCP (50000) - 0.0.0.0/0
```

### 3. Connect & Run Setup
```bash
# SSH into instance
ssh -i your-key.pem ec2-user@YOUR_INSTANCE_IP

# Download and run setup script
curl -O https://raw.githubusercontent.com/your-repo/python-automation/main/setup-ec2-jenkins.sh
chmod +x setup-ec2-jenkins.sh
./setup-ec2-jenkins.sh

# Wait 2-3 minutes for Jenkins to start
```

### 4. Access Jenkins
```
URL: http://YOUR_INSTANCE_IP:8080
Password: (shown in script output)
```

---

## 📁 Files Created

| File | Purpose |
|------|---------|
| **Dockerfile** | Multi-stage Docker build for Python project |
| **Jenkinsfile** | CI/CD pipeline definition (Pipeline as Code) |
| **docker-compose.yml** | Local development with Jenkins, PostgreSQL, Redis |
| **setup-ec2-jenkins.sh** | Automated EC2 setup script |
| **AWS-EC2-SETUP-GUIDE.md** | Detailed setup instructions |
| **.env.template** | Environment variables template |

---

## 🏗️ Architecture

```
┌─────────────────────────────────────────────┐
│           GitHub Repository                  │
│  (python-automation with Jenkinsfile)        │
└────────────────┬────────────────────────────┘
                 │
                 ▼ (Webhook)
┌─────────────────────────────────────────────┐
│      AWS EC2 Instance (t2.medium)            │
│  ┌───────────────────────────────────────┐  │
│  │   Jenkins Container (Port 8080)       │  │
│  │  - Monitors GitHub                    │  │
│  │  - Triggers builds                    │  │
│  │  - Manages pipelines                  │  │
│  └───────────────────────────────────────┘  │
│                 │                            │
│                 ▼                            │
│  ┌───────────────────────────────────────┐  │
│  │  Docker Build                         │  │
│  │  - Build image                        │  │
│  │  - Run tests                          │  │
│  │  - Security scan                      │  │
│  └───────────────────────────────────────┘  │
│                 │                            │
│                 ▼                            │
│  ┌───────────────────────────────────────┐  │
│  │  AWS ECR Registry                     │  │
│  │  (Container image storage)            │  │
│  └───────────────────────────────────────┘  │
└─────────────────────────────────────────────┘
```

---

## ⚙️ Jenkinsfile Pipeline Stages

```
1. Checkout
   └─ Git clone from GitHub

2. Environment Setup
   └─ Verify Java, Docker, Python

3. Build Docker Image
   └─ Build: python-automation:BUILD_NUMBER

4. Code Quality Analysis
   └─ Pylint, code smell detection

5. Run Tests
   └─ Unit tests, integration tests

6. Security Scan
   └─ Bandit, vulnerability detection

7. Push to ECR
   └─ Tag and push to AWS ECR

8. Deploy to EC2
   └─ SSH to production instance

9. Smoke Tests
   └─ Verify application health

10. Notifications
    └─ Slack, Email alerts
```

---

## 🔐 Security Checklist

- [ ] Restrict EC2 security group to your IP for SSH
- [ ] Create IAM role with minimal ECR permissions
- [ ] Store credentials in Jenkins secrets, not Jenkinsfile
- [ ] Use GitHub personal access tokens (not passwords)
- [ ] Enable VPC for EC2 instance
- [ ] Regular Jenkins backups
- [ ] Enable Jenkins authentication
- [ ] Update Jenkins plugins regularly
- [ ] Use .env files for sensitive data
- [ ] Monitor CloudWatch logs

---

## 📊 Pipeline Configuration

### Build Triggers
- **GitHub Webhook**: Automatic on push
- **Poll SCM**: Every 15 minutes (backup)
- **Manual**: Click "Build Now"

### Parameters
```groovy
ENVIRONMENT: dev, staging, production
RUN_TESTS: true/false
PUSH_TO_ECR: true/false
```

### Docker Build Options
```dockerfile
--build-arg ENVIRONMENT=production
--label build.number=${BUILD_NUMBER}
--label git.commit=${GIT_COMMIT}
```

---

## 🐳 Docker Commands (For Reference)

```bash
# Build image locally
docker build -t python-automation:latest .

# Run container
docker run -d --name automation python-automation:latest

# View logs
docker logs -f automation

# Stop container
docker stop automation

# Remove image
docker rmi python-automation:latest

# Push to ECR
docker tag python-automation:latest ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/python-automation:latest
docker push ACCOUNT.dkr.ecr.us-east-1.amazonaws.com/python-automation:latest
```

---

## 📈 Monitoring

### Jenkins Metrics
- Build success/failure rate
- Build time trends
- Pipeline stage durations

### CloudWatch Metrics
- EC2 CPU usage
- Memory usage
- Network I/O
- Disk usage

### Application Logs
```bash
# View application logs
docker logs -f jenkins-master

# View specific container
docker logs python-automation-dev

# Tail logs
docker logs -f --tail 100 container-name
```

---

## 🆘 Common Issues & Solutions

### Issue: Jenkins won't start
```bash
# Solution: Check logs and restart
docker logs jenkins-master
docker restart jenkins-master
```

### Issue: Docker permission denied
```bash
# Solution: Add user to docker group
sudo usermod -aG docker $USER
newgrp docker
```

### Issue: ECR login fails
```bash
# Solution: Check IAM permissions
aws iam get-user
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin ACCOUNT.dkr.ecr.us-east-1.amazonaws.com
```

### Issue: Build timeout
```bash
# Solution: Increase timeout in Jenkinsfile
timeout(time: 2, unit: 'HOURS')
```

### Issue: Insufficient disk space
```bash
# Solution: Clean Docker artifacts
docker system prune -a
df -h
```

---

## 📝 Next Steps

1. **Setup GitHub Webhook**
   - GitHub Repo → Settings → Webhooks
   - Payload URL: `http://YOUR_JENKINS_IP:8080/github-webhook/`
   - Events: Push events

2. **Configure Notifications**
   - Email: Manage Jenkins → Configure System → E-mail
   - Slack: Install Slack plugin, add webhook

3. **Set Up Monitoring**
   - CloudWatch logs
   - Jenkins metrics
   - Application health checks

4. **Backup Strategy**
   - Automate Jenkins home backup
   - Store in S3
   - Weekly backups

5. **Scale & Optimize**
   - Use Jenkins agents for parallel builds
   - Implement blue/green deployments
   - Add automated rollback

---

## 📚 Resource Links

| Resource | URL |
|----------|-----|
| Jenkins Docs | https://www.jenkins.io/doc/ |
| Docker Docs | https://docs.docker.com/ |
| AWS EC2 | https://docs.aws.amazon.com/ec2/ |
| AWS ECR | https://docs.aws.amazon.com/ecr/ |
| Pipeline Syntax | http://JENKINS_IP:8080/pipeline-syntax/ |
| GitHub Webhooks | https://docs.github.com/en/developers/webhooks-and-events/webhooks |

---

## 💰 Cost Estimation (AWS)

| Service | Tier | Cost/Month |
|---------|------|-----------|
| EC2 (t2.medium) | On-demand | $30-40 |
| Data Transfer | Out | $5-10 |
| ECR Storage | Per GB | $0.10 |
| **Total** | | **$35-50** |

*Free tier: EC2 (t2.micro: 750 hrs/month)*

---

## ✅ Verification Checklist

After setup, verify:

- [ ] EC2 instance is running
- [ ] Security group rules are correct
- [ ] Jenkins is accessible at port 8080
- [ ] GitHub webhook is configured
- [ ] Jenkins can connect to Docker
- [ ] IAM role has ECR permissions
- [ ] First build completes successfully
- [ ] Docker images are pushed to ECR
- [ ] Application runs without errors
- [ ] Logs are being captured

---

## 🎯 Summary

You now have:
- ✅ Automated EC2 setup script
- ✅ Multi-stage Dockerfile
- ✅ Complete Jenkinsfile pipeline
- ✅ Docker Compose for local testing
- ✅ Detailed setup documentation
- ✅ Environment templates
- ✅ Security best practices
- ✅ Troubleshooting guide

Start with `./setup-ec2-jenkins.sh` and follow the output instructions!

---

**Version**: 1.0  
**Last Updated**: January 30, 2026  
**Status**: Production Ready ✅
