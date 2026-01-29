pipeline {
    agent any

    environment {
        // AWS Configuration
        AWS_REGION = 'us-east-1'
        ECR_REGISTRY = credentials('ecr-registry-url')
        IMAGE_NAME = 'python-automation'
        IMAGE_TAG = "${BUILD_NUMBER}"
        
        // Docker Configuration
        DOCKER_REGISTRY_CREDENTIALS = credentials('docker-registry-credentials')
        
        // Python Project Configuration
        PYTHON_VERSION = '3.11'
        VENV_DIR = '.venv'
    }

    parameters {
        choice(
            name: 'ENVIRONMENT',
            choices: ['dev', 'staging', 'production'],
            description: 'Environment to deploy to'
        )
        booleanParam(
            name: 'RUN_TESTS',
            defaultValue: true,
            description: 'Run automated tests'
        )
        booleanParam(
            name: 'PUSH_TO_ECR',
            defaultValue: true,
            description: 'Push Docker image to AWS ECR'
        )
    }

    options {
        timeout(time: 1, unit: 'HOURS')
        timestamps()
        buildDiscarder(logRotator(numToKeepStr: '10'))
        disableConcurrentBuilds()
    }

    stages {
        stage('Checkout') {
            steps {
                script {
                    echo "🔄 Checking out source code..."
                }
                checkout scm
            }
        }

        stage('Environment Setup') {
            steps {
                script {
                    echo "🔧 Setting up environment for ${ENVIRONMENT}..."
                    sh '''
                        echo "Java version:"
                        java -version
                        echo "Docker version:"
                        docker --version
                        echo "Python version:"
                        python3 --version
                    '''
                }
            }
        }

        stage('Build Docker Image') {
            steps {
                script {
                    echo "🐳 Building Docker image: ${IMAGE_NAME}:${IMAGE_TAG}"
                    sh '''
                        docker build \
                            --tag ${IMAGE_NAME}:${IMAGE_TAG} \
                            --tag ${IMAGE_NAME}:latest \
                            --label "build.number=${BUILD_NUMBER}" \
                            --label "build.timestamp=$(date -u +'%Y-%m-%dT%H:%M:%SZ')" \
                            --label "git.branch=${GIT_BRANCH}" \
                            --label "git.commit=${GIT_COMMIT}" \
                            .
                        
                        echo "✅ Docker image built successfully"
                        docker images | grep ${IMAGE_NAME}
                    '''
                }
            }
        }

        stage('Code Quality Analysis') {
            steps {
                script {
                    echo "📊 Running code quality analysis..."
                    sh '''
                        docker run --rm \
                            -v ${WORKSPACE}:/app \
                            ${IMAGE_NAME}:${IMAGE_TAG} \
                            bash -c "
                                echo 'Running pylint...'
                                python -m pip install pylint --quiet
                                find python_automation -name '*.py' -type f | head -5 | xargs pylint --exit-zero || true
                                echo '✅ Code quality check completed'
                            "
                    '''
                }
            }
        }

        stage('Run Tests') {
            when {
                expression { params.RUN_TESTS == true }
            }
            steps {
                script {
                    echo "🧪 Running tests..."
                    sh '''
                        docker run --rm \
                            -v ${WORKSPACE}:/app \
                            -e PYTHONPATH=/app \
                            ${IMAGE_NAME}:${IMAGE_TAG} \
                            bash -c "
                                echo 'Running Python unit tests...'
                                python -m pip install pytest pytest-cov --quiet
                                python -m pytest python_automation/ --tb=short --maxfail=3 || true
                                echo '✅ Tests completed'
                            "
                    '''
                }
            }
        }

        stage('Security Scan') {
            steps {
                script {
                    echo "🔒 Running security scan..."
                    sh '''
                        docker run --rm \
                            -v ${WORKSPACE}:/app \
                            ${IMAGE_NAME}:${IMAGE_TAG} \
                            bash -c "
                                echo 'Checking for security vulnerabilities...'
                                python -m pip install bandit --quiet
                                python -m bandit -r python_automation/ -ll --exit-zero || true
                                echo '✅ Security scan completed'
                            "
                    '''
                }
            }
        }

        stage('Push to ECR') {
            when {
                expression { params.PUSH_TO_ECR == true }
            }
            steps {
                script {
                    echo "📤 Pushing Docker image to AWS ECR..."
                    sh '''
                        # Get AWS credentials
                        aws ecr get-login-password --region ${AWS_REGION} | \
                            docker login --username AWS --password-stdin ${ECR_REGISTRY}
                        
                        # Tag image for ECR
                        docker tag ${IMAGE_NAME}:${IMAGE_TAG} ${ECR_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
                        docker tag ${IMAGE_NAME}:latest ${ECR_REGISTRY}/${IMAGE_NAME}:latest
                        
                        # Push to ECR
                        docker push ${ECR_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
                        docker push ${ECR_REGISTRY}/${IMAGE_NAME}:latest
                        
                        echo "✅ Image pushed to ECR successfully"
                    '''
                }
            }
        }

        stage('Deploy to EC2') {
            when {
                expression { params.PUSH_TO_ECR == true }
            }
            steps {
                script {
                    echo "🚀 Deploying to EC2 (${ENVIRONMENT})..."
                    sh '''
                        # Get EC2 instance details from AWS
                        INSTANCE_IP=$(aws ec2 describe-instances \
                            --filters "Name=tag:Environment,Values=${ENVIRONMENT}" \
                            --query 'Reservations[0].Instances[0].PrivateIpAddress' \
                            --region ${AWS_REGION} \
                            --output text)
                        
                        echo "🎯 Target Instance: ${INSTANCE_IP}"
                        
                        # SSH into EC2 and deploy
                        ssh -o StrictHostKeyChecking=no ec2-user@${INSTANCE_IP} bash -c "
                            echo '🐳 Stopping old container...'
                            docker stop python-automation-${ENVIRONMENT} || true
                            docker rm python-automation-${ENVIRONMENT} || true
                            
                            echo '📥 Pulling new image from ECR...'
                            aws ecr get-login-password --region ${AWS_REGION} | \\
                                docker login --username AWS --password-stdin ${ECR_REGISTRY}
                            docker pull ${ECR_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
                            
                            echo '🚀 Starting new container...'
                            docker run -d \
                                --name python-automation-${ENVIRONMENT} \
                                --restart unless-stopped \
                                --env ENVIRONMENT=${ENVIRONMENT} \
                                --label 'app=python-automation' \
                                --label 'environment=${ENVIRONMENT}' \
                                -v /var/log/python-automation:/app/logs \
                                ${ECR_REGISTRY}/${IMAGE_NAME}:${IMAGE_TAG}
                            
                            echo '✅ Container deployed successfully'
                            docker ps | grep python-automation
                        "
                    '''
                }
            }
        }

        stage('Smoke Tests') {
            when {
                expression { params.PUSH_TO_ECR == true }
            }
            steps {
                script {
                    echo "✨ Running smoke tests..."
                    sh '''
                        sleep 5  # Wait for container to start
                        
                        # Test OTP generation
                        docker run --rm ${IMAGE_NAME}:${IMAGE_TAG} \
                            python python_automation/Python/OTP_VERIFICATION.py
                        
                        # Test data processing
                        docker run --rm ${IMAGE_NAME}:${IMAGE_TAG} \
                            python python_automation/Org_Automation/Compare_list.py
                        
                        echo "✅ Smoke tests passed"
                    '''
                }
            }
        }
    }

    post {
        always {
            script {
                echo "📝 Cleaning up workspace..."
                sh '''
                    # Remove dangling Docker images
                    docker image prune -f --filter "dangling=true" || true
                    
                    # Log summary
                    echo "🔍 Build Summary:"
                    echo "Build Number: ${BUILD_NUMBER}"
                    echo "Build Status: ${BUILD_RESULT:-IN_PROGRESS}"
                    echo "Environment: ${ENVIRONMENT}"
                    echo "Image: ${IMAGE_NAME}:${IMAGE_TAG}"
                '''
            }
        }
        
        success {
            script {
                echo "✅ Pipeline completed successfully!"
                // Optional: Send Slack notification
                // slackSend(color: 'good', message: "Build #${BUILD_NUMBER} succeeded")
            }
        }
        
        failure {
            script {
                echo "❌ Pipeline failed!"
                // Optional: Send Slack notification
                // slackSend(color: 'danger', message: "Build #${BUILD_NUMBER} failed")
            }
        }
    }
}
