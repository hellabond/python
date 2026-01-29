#!/bin/bash

################################################################################
# AWS EC2 Setup Script for Jenkins & Docker
# Purpose: Automate Jenkins and Docker installation on EC2 instance
# OS: Amazon Linux 2 / Ubuntu 20.04+
################################################################################

set -e  # Exit on error

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

################################################################################
# 1. System Updates
################################################################################
log_info "Step 1: Updating system packages..."

sudo yum update -y || sudo apt-get update -y

log_success "System packages updated"

################################################################################
# 2. Install Java (Required for Jenkins)
################################################################################
log_info "Step 2: Installing Java..."

if command -v java &> /dev/null; then
    log_warning "Java already installed: $(java -version 2>&1 | head -n 1)"
else
    # For Amazon Linux 2
    if grep -qi amazon /etc/os-release; then
        sudo amazon-linux-extras install java-11-openjdk java-11-openjdk-devel -y
    # For Ubuntu
    elif grep -qi ubuntu /etc/os-release; then
        sudo apt-get install -y openjdk-11-jdk openjdk-11-jdk-headless
    fi
fi

log_success "Java installed: $(java -version 2>&1 | head -n 1)"

################################################################################
# 3. Install Docker
################################################################################
log_info "Step 3: Installing Docker..."

if command -v docker &> /dev/null; then
    log_warning "Docker already installed: $(docker --version)"
else
    if grep -qi amazon /etc/os-release; then
        sudo amazon-linux-extras install docker -y
    elif grep -qi ubuntu /etc/os-release; then
        sudo apt-get install -y docker.io
    fi
    
    # Add current user to docker group
    sudo usermod -aG docker $(whoami)
    sudo usermod -aG docker ec2-user || true
fi

# Start Docker service
sudo systemctl start docker
sudo systemctl enable docker

log_success "Docker installed: $(docker --version)"

################################################################################
# 4. Install Docker Compose
################################################################################
log_info "Step 4: Installing Docker Compose..."

if command -v docker-compose &> /dev/null; then
    log_warning "Docker Compose already installed: $(docker-compose --version)"
else
    sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
    sudo chmod +x /usr/local/bin/docker-compose
fi

log_success "Docker Compose installed: $(docker-compose --version)"

################################################################################
# 5. Create Required Directories
################################################################################
log_info "Step 5: Creating required directories..."

# Jenkins directories
sudo mkdir -p /var/jenkins_home
sudo mkdir -p /var/lib/jenkins

# Application directories
mkdir -p ~/python-automation
mkdir -p ~/python-automation/logs
mkdir -p ~/python-automation/data

# Change ownership
sudo chown $(whoami):docker /var/jenkins_home
sudo chown $(whoami):docker /var/lib/jenkins

log_success "Directories created"

################################################################################
# 6. Clone GitHub Repository (if URL provided)
################################################################################
log_info "Step 6: Setting up Python Automation project..."

REPO_URL="${1:-https://github.com/your-username/python-automation.git}"
PROJECT_DIR="$HOME/python-automation"

if [ ! -d "$PROJECT_DIR/.git" ]; then
    log_info "Cloning repository: $REPO_URL"
    git clone "$REPO_URL" "$PROJECT_DIR" || log_warning "Failed to clone repository"
else
    log_info "Repository already exists, pulling latest changes..."
    cd "$PROJECT_DIR"
    git pull || log_warning "Failed to pull latest changes"
fi

# Copy .env.template if .env doesn't exist
if [ -f "$PROJECT_DIR/.env.template" ] && [ ! -f "$PROJECT_DIR/.env" ]; then
    cp "$PROJECT_DIR/.env.template" "$PROJECT_DIR/.env"
    log_warning "Created .env from template - please edit with your credentials"
fi

log_success "Project setup completed"

################################################################################
# 7. Install Jenkins via Docker (Recommended)
################################################################################
log_info "Step 7: Setting up Jenkins container..."

# Create Jenkins network
docker network create jenkins-network || log_warning "Network already exists"

# Run Jenkins container
docker run -d \
    --name jenkins-master \
    --restart unless-stopped \
    --network jenkins-network \
    -p 8080:8080 \
    -p 50000:50000 \
    -v jenkins_home:/var/jenkins_home \
    -v /var/run/docker.sock:/var/run/docker.sock \
    -v /usr/bin/docker:/usr/bin/docker \
    -e JAVA_OPTS="-Xmx1024m -Xms512m" \
    jenkins/jenkins:lts-jdk11

log_success "Jenkins container started"

################################################################################
# 8. Wait for Jenkins to Start
################################################################################
log_info "Step 8: Waiting for Jenkins to start (this may take 2-3 minutes)..."

JENKINS_URL="http://localhost:8080"
MAX_RETRIES=60
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    if curl -s -o /dev/null -w "%{http_code}" $JENKINS_URL | grep -q "200"; then
        log_success "Jenkins is running!"
        break
    fi
    
    RETRY_COUNT=$((RETRY_COUNT + 1))
    echo -ne "\rWaiting... ($RETRY_COUNT/$MAX_RETRIES)"
    sleep 2
done

if [ $RETRY_COUNT -eq $MAX_RETRIES ]; then
    log_error "Jenkins failed to start. Check logs with: docker logs jenkins-master"
fi

################################################################################
# 9. Get Jenkins Initial Admin Password
################################################################################
log_info "Step 9: Retrieving Jenkins initial setup information..."

sleep 5  # Wait a bit more for Jenkins to fully initialize

JENKINS_PASSWORD=$(docker exec jenkins-master cat /var/jenkins_home/secrets/initialAdminPassword 2>/dev/null || echo "ERROR")

if [ "$JENKINS_PASSWORD" != "ERROR" ]; then
    log_success "Jenkins Initial Admin Password:"
    echo -e "${YELLOW}$JENKINS_PASSWORD${NC}"
else
    log_warning "Could not retrieve password. Try: docker logs jenkins-master"
fi

################################################################################
# 10. Build Python Application Docker Image
################################################################################
log_info "Step 10: Building Python automation Docker image..."

if [ -f "$PROJECT_DIR/Dockerfile" ]; then
    cd "$PROJECT_DIR"
    docker build -t python-automation:latest -t python-automation:v1.0.0 .
    log_success "Python automation image built"
else
    log_warning "Dockerfile not found in $PROJECT_DIR"
fi

################################################################################
# 11. Configure AWS Credentials for Jenkins (if needed)
################################################################################
log_info "Step 11: Setting up AWS credentials..."

log_warning "You need to configure AWS credentials for ECR access."
log_info "SSH into the container and add credentials:"
log_info "  docker exec -it jenkins-master bash"
log_info "Then configure AWS CLI:"
log_info "  aws configure"

################################################################################
# 12. Display Setup Summary
################################################################################
log_info "Step 12: Setup Summary"

echo -e "\n${GREEN}════════════════════════════════════════════════════════════${NC}"
echo -e "${GREEN}Jenkins & Docker Setup Completed Successfully!${NC}"
echo -e "${GREEN}════════════════════════════════════════════════════════════${NC}\n"

echo -e "${BLUE}Jenkins Access:${NC}"
echo "  URL: ${YELLOW}http://$(hostname -I | awk '{print $1}'):8080${NC}"
echo "  Initial Admin Password: ${YELLOW}See above${NC}"

echo -e "\n${BLUE}Docker Information:${NC}"
echo "  Docker Version: $(docker --version)"
echo "  Docker Compose Version: $(docker-compose --version)"

echo -e "\n${BLUE}Project Directory:${NC}"
echo "  Location: ${YELLOW}$PROJECT_DIR${NC}"

echo -e "\n${BLUE}Running Containers:${NC}"
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo -e "\n${BLUE}Next Steps:${NC}"
echo "  1. Access Jenkins: ${YELLOW}http://$(hostname -I | awk '{print $1}'):8080${NC}"
echo "  2. Complete Jenkins initial setup (install suggested plugins)"
echo "  3. Create a new pipeline job and point to your Jenkinsfile"
echo "  4. Configure GitHub/GitLab webhook for automatic builds"
echo "  5. Configure AWS ECR credentials in Jenkins"
echo "  6. Run your first build!"

echo -e "\n${BLUE}Useful Docker Commands:${NC}"
echo "  View logs:          ${YELLOW}docker logs -f jenkins-master${NC}"
echo "  Enter container:    ${YELLOW}docker exec -it jenkins-master bash${NC}"
echo "  Stop container:     ${YELLOW}docker stop jenkins-master${NC}"
echo "  Start container:    ${YELLOW}docker start jenkins-master${NC}"

echo -e "\n${GREEN}════════════════════════════════════════════════════════════${NC}\n"

################################################################################
# 13. Install Additional Tools (Optional)
################################################################################
log_info "Installing additional tools..."

# Git
if ! command -v git &> /dev/null; then
    sudo yum install -y git || sudo apt-get install -y git
fi

# AWS CLI
if ! command -v aws &> /dev/null; then
    curl "https://awscli.amazonaws.com/awscli-exe-linux-x86_64.zip" -o "awscliv2.zip"
    unzip awscliv2.zip
    sudo ./aws/install
    rm -rf aws awscliv2.zip
fi

# kubectl (for Kubernetes if needed)
# curl -LO "https://dl.k8s.io/release/$(curl -L -s https://dl.k8s.io/release/stable.txt)/bin/linux/amd64/kubectl"
# sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl

log_success "Additional tools installed"

echo -e "\n${GREEN}✅ Setup Complete!${NC}"
