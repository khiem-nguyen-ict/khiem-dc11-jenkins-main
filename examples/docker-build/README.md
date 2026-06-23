# Example 3: Docker Build Pipeline

Learn how Jenkins integrates with Docker for building, testing, and pushing container images.

## What It Does

```
Pull Code → Build Image → Run Tests in Container → Scan Image → Push to Registry
```

## The Jenkinsfile

```groovy
pipeline {
    agent {
        label 'docker-agent'
    }

    environment {
        APP_NAME = 'khiem-dc11-jenkins'
        REGISTRY = 'docker.io'
        IMAGE_REPO = 'khiemnguyen'
        DOCKERHUB_CREDS = credentials('dockerhub-credentials')
    }

    stages {
        // =====================================================
        // Stage 1: Checkout
        // =====================================================
        stage('Checkout') {
            steps {
                checkout scm
                echo "Checked out: ${env.GIT_COMMIT}"
            }
        }

        // =====================================================
        // Stage 2: Build Docker Image
        // =====================================================
        stage('Docker Build') {
            steps {
                script {
                    echo 'Building Docker image...'
                    
                    // Define image tag with version
                    env.IMAGE_TAG = "${IMAGE_REPO}/${APP_NAME}:${env.BUILD_NUMBER}"
                    env.IMAGE_LATEST = "${IMAGE_REPO}/${APP_NAME}:latest"
                    
                    // Build the image
                    dockerImage = docker.build(IMAGE_TAG)
                    
                    echo "Image built: ${IMAGE_TAG}"
                }
            }
        }

        // =====================================================
        // Stage 3: Run Tests in Container
        // =====================================================
        stage('Test in Container') {
            steps {
                script {
                    echo 'Running tests inside Docker container...'
                    
                    // Run tests INSIDE the container
                    dockerImage.inside {
                        sh '''
                            echo "Inside container!"
                            uname -a
                            node --version || echo "No node"
                            
                            # Run your tests
                            npm audit || echo "No npm"
                        '''
                    }
                }
            }
        }

        // =====================================================
        // Stage 4: Security Scan
        // =====================================================
        stage('Security Scan') {
            steps {
                script {
                    echo 'Scanning Docker image for vulnerabilities...'
                    
                    // Use Trivy to scan the built image
                    // Returns non-zero exit code if HIGH/CRITICAL vulnerabilities found
                    sh """
                        which trivy && trivy image \
                            --exit-code 1 \
                            --severity HIGH,CRITICAL \
                            --no-progress \
                            ${env.IMAGE_TAG} || true
                    """
                }
            }
        }

        // =====================================================
        // Stage 5: Push to Docker Hub (main branch only)
        // =====================================================
        stage('Push to Registry') {
            when { branch 'main' }
            steps {
                script {
                    echo "Pushing to ${REGISTRY}..."
                    
                    // Login to Docker Hub
                    docker.withRegistry('', DOCKERHUB_CREDS) {
                        // Push versioned tag
                        dockerImage.push(env.BUILD_NUMBER)
                        
                        // Also push as 'latest' on main branch
                        dockerImage.push('latest')
                        
                        echo "✅ Pushed: ${env.IMAGE_TAG}"
                        echo "✅ Pushed: ${env.IMAGE_LATEST}"
                    }
                }
            }
        }
    }

    post {
        always {
            echo 'Cleaning up...'
            // Remove local image to save space
            script {
                sh "docker rmi ${env.IMAGE_TAG} || true"
                sh "docker rmi ${env.IMAGE_LATEST} || true"
            }
            cleanWs()
        }
        success {
            echo '✅ Docker build pipeline completed!'
        }
        failure {
            echo '❌ Docker build pipeline failed!'
        }
    }
}
```

## The Dockerfile

```dockerfile
# Stage 1: Build
FROM node:20-alpine AS builder
WORKDIR /app

# Install dependencies first (Docker layer caching)
COPY package*.json ./
RUN npm ci --only=production

# Copy source and build
COPY . .
RUN npm run build

# Stage 2: Production (smaller final image)
FROM node:20-alpine
WORKDIR /app

# Copy from builder
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules
COPY --from=builder /app/package.json ./

# Non-root user (security best practice)
RUN addgroup -g 1001 -S appjs && \
    adduser -S appjs -u 1001
USER appjs

# Expose port
EXPOSE 3000

# Health check (Docker HEALTHCHECK)
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD node healthcheck.js || exit 1

# Start application
CMD ["node", "dist/server.js"]
```

## Docker Agent Setup

### Option A: Docker-in-Docker (DinD)

```yaml
# docker-compose.yml
services:
  jenkins:
    image: jenkins/jenkins:lts
    ports:
      - "8080:8080"
    volumes:
      - jenkins_home:/var/jenkins_home
      - /var/run/docker.sock:/var/run/docker.sock  # Share Docker socket

  docker-agent:
    image: docker:24-dind
    privileged: true  # Required for DinD
```

### Option B: Mount Docker Socket

```yaml
# Simpler and often preferred
volumes:
  - /usr/bin/docker:/usr/bin/docker:ro
  - /var/run/docker.sock:/var/run/docker.sock
```

### Option C: Jenkins Plugin (Cloud)

Use the **Docker plugin** to dynamically spin up agents:

1. Manage Jenkins → Manage Plugins → Available → **Docker plugin**
2. Manage Jenkins → Manage Nodes and Clouds → Configure Clouds → Add Docker:
   - Docker Host URI: `unix:///var/run/docker.sock`
   - Image: `jenkins/agent:latest`
   - Label: `docker-agent`

## Common Commands

```bash
# Test Docker image locally
docker build -t myapp:test .
docker run -p 3000:3000 myapp:test

# Scan with Trivy (install first: brew install trivy)
trivy image myapp:test
trivy image --severity CRITICAL myapp:test

# Push to Docker Hub
docker login
docker tag myapp:test docker.io/khiemnguyen/myapp:1
docker push docker.io/khiemnguyen/myapp:1
```

## Best Practices for Docker in CI

```groovy
// 1. Use specific tags, not 'latest' in builds
docker.build('myapp:${BUILD_NUMBER}')  // ✅
docker.build('myapp')                    // ❌ (uses :latest)

// 2. Use layer caching
// In Dockerfile, order = least to most frequently changing:
# COPY package.json (rarely changes)
# RUN npm ci (depends on package.json)
# COPY src/ (changes often)
# RUN npm run build (depends on src/)

// 3. Multi-stage builds = smaller images
// COPY --from=builder /app /app

// 4. Don't run as root
# USER appjs (not root)

// 5. Use .dockerignore
# node_modules
# .git
# .env
# build/
# *.md
```

---

**Next:** [Deployment Pipeline Example →](../deployment-pipeline/)
