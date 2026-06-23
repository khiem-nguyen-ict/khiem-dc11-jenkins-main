# Best Practices

Production-ready DevOps best practices for Jenkins pipelines and CI/CD workflows.

## Table of Contents

1. [Pipeline as Code](#pipeline-as-code)
2. [Version Control](#version-control)
3. [Secret Management](#secret-management)
4. [Build Reproducibility](#build-reproducibility)
5. [Security Scanning](#security-scanning)
6. [Artifact Versioning](#artifact-versioning)
7. [Rollback Strategies](#rollback-strategies)
8. [Monitoring](#monitoring)

---

## Pipeline as Code

### ✅ Do

- ✅ Always use **Declarative Pipeline** syntax
- ✅ Store `Jenkinsfile` in the root of your repository
- ✅ Use meaningful stage names: `Build`, `Test`, not `Stage 1`, `Stage 2`
- ✅ Add comments explaining complex logic
- ✅ Use `script` block only when necessary (breaks Declarative structure)
- ✅ Keep stages independent - don't make Stage 2 depend on Stage 1's internal state
- ✅ Use labels for agent selection - never hardcode agent names

```groovy
// ✅ GOOD - Declarative, readable, structured
pipeline {
    agent { label 'docker-build' }
    stages {
        stage('Build') {
            steps {
                echo 'Building application'
                sh 'mvn clean package'
            }
        }
        stage('Test') {
            steps {
                sh 'mvn test'
            }
        }
    }
}
```

### ❌ Don't

- ❌ Don't use Scripted Pipeline (node { }) unless absolutely necessary
- ❌ Don't hardcode agent names (no `agent { docker 'node:20' }` on controllers)
- ❌ Don't put logic in `environment` block - only static values
- ❌ Don't use `checkout scm` repeatedly for the same repo

---

## Version Control

### Jenkinsfile Best Practices

```groovy
// Jenkinsfile should be:
// 1. At the root of your repository
// 2. Named exactly "Jenkinsfile" (capital J, no extension)
// 3. Tracked in version control
// 4. Reviewed via Pull Requests
```

### Branch-Specific Pipelines

```groovy
pipeline {
    agent any
    stages {
        stage('Lint & Unit Test') {
            when {
                anyOf {
                    branch 'develop'
                    branch 'feature/*'
                }
            }
            steps {
                echo 'Running fast checks'
                sh 'npm run lint && npm run test:unit'
            }
        }
        stage('Integration Tests') {
            when { branch 'develop' }
            steps {
                echo 'Running integration tests'
            }
        }
        stage('Security Scan') {
            when {
                anyOf {
                    branch 'main'
                    branch 'release/*'
                }
            }
            steps {
                sh 'npm audit'
                sh 'snyk test'
            }
        }
        stage('Deploy to Staging') {
            when { branch 'develop' }
            steps {
                echo 'Deploying to staging'
            }
        }
        stage('Deploy to Production') {
            when { branch 'main' }
            steps {
                // Manual approval required
                input message: 'Deploy to production?', ok: 'OK'
                echo 'Deploying to production!'
            }
        }
    }
}
```

---

## Secret Management

### The Golden Rule

> **Never commit secrets to version control. Always use Jenkins Credentials.**

### Credential Hierarchy

| Method | Security Level | Use Case |
|--------|---------------|----------|
| `credentials('ID')` | High | Global secrets |
| `withCredentials {}` | High | Wrapping a block |
| `sshagent {}` | High | SSH operations |
| `docker.withRegistry {}` | High | Docker login |
| Hardcoded strings | ❌ **NEVER** | N/A |

### Rotation Strategy

```groovy
// Use credential variables that can be rotated without changing code
environment {
    DOCKER_CREDS = credentials('dockerhub-credentials')
}
// When you need to rotate: just update the credential in Jenkins UI
// No code changes needed!
```

### Audit Trail

```groovy
// Use the Credentials Binding plugin for non-Docker credentials
withCredentials([string(credentialsId: 'api-key', variable: 'API_KEY')]) {
    // API_KEY is automatically masked in logs
    sh '''
        # Note: the API_KEY variable works here
        # It's masked in console output: ********
        curl -H "Authorization: Bearer ${API_KEY}"
    '''
}
```

---

## Build Reproducibility

### Key Concepts

**A build is reproducible if anyone can run it and get the same result.**

### Achieving Reproducibility

```groovy
// 1. Pin ALL versions
pipeline {
    agent {
        docker {
            image 'node:20.11.0'          // ❌ vs node:latest (bad)
            args '-u root'
        }
    }
    stages {
        stage('Install Dependencies') {
            steps {
                // Use lock files
                sh 'npm ci'               // ❌ npm install (non-deterministic)
                sh 'pip install -r requirements.txt --constraint constraints.txt'
            }
        }
    }
}

// 2. Use lockfiles
// # package-lock.json (committed to git)
// # npm-shrinkwrap.json (for production)
```

### Checksums for Build Artifacts

```groovy
stage('Package') {
    steps {
        sh '''
            # Calculate SHA256 of build artifact
            sha256sum build/app.jar > build/app.jar.sha256
            
            # Store both
            archiveArtifacts artifacts: 'build/app.jar,build/app.jar.sha256'
        '''
    }
}
```

---

## Security Scanning

### When to Scan

| Scan Type | When | Tool |
|-----------|------|------|
| **SAST** (Static Analysis) | Commit/PR | SonarQube, Checkmarx |
| **Dependency Scan** | Every build | OWASP Dependency-Check, Snyk |
| **Container Scan** | After Docker build | Trivy, Clair, Grype |
| **DAST** (Dynamic Analysis) | Staging | OWASP ZAP, Burp Suite |

### Security Pipeline Example

```groovy
pipeline {
    agent any
    stages {
        stage('Lint & SAST') {
            steps {
                sh 'npm run lint'
                sh 'sonar-scanner'
            }
        }
        stage('Dependency Scan') {
            steps {
                sh 'npm audit --audit-level=high'
                sh 'snyk test --severity-threshold=high'
            }
        }
        stage('Docker Build') {
            steps {
                script {
                    dockerImage = docker.build("${IMAGE_NAME}")
                }
            }
        }
        stage('Container Scan') {
            steps {
                sh '''
                    trivy image --exit-code 1 --severity HIGH,CRITICAL ${IMAGE_NAME}
                '''
            }
        }
        stage('DAST (Staging)') {
            when { branch 'develop' }
            steps {
                sh 'zaproxy-baseline.py -t https://staging.example.com'
            }
        }
    }
}
```

---

## Artifact Versioning

### Semantic Versioning

```
vMAJOR.MINOR.PATCH
    │      │       │
    │      │       └── Bug fixes
    │      └────────── New features (backwards compatible)
    └────────────────── Breaking changes
```

### Tagging Strategy

```bash
# Development builds
v0.1.0-develop.42        # Build 42 of 0.1.0 in dev

# Release candidates
v1.0.0-rc.1
v1.0.0-rc.2

# Production releases
v1.0.0
v1.1.0
v2.0.0
```

### Version in Pipeline

```groovy
def getVersion() {
    // Get version from git tag or version file
    def tag = sh(script: 'git describe --tags --always 2>/dev/null', returnStdout: true).trim()
    if (tag) return tag
    return "v${BUILD_NUMBER}-SNAPSHOT"
}

pipeline {
    stages {
        stage('Get Version') {
            steps {
                script {
                    env.BUILD_VERSION = getVersion()
                    echo "Building version: ${env.BUILD_VERSION}"
                }
            }
        }
        stage('Build & Tag') {
            steps {
                script {
                    dockerImage = docker.build("${IMAGE_NAME}:${env.BUILD_VERSION}")
                }
            }
        }
        stage('Push') {
            steps {
                script {
                    docker.withRegistry('', credentialsId) {
                        dockerImage.push("${env.BUILD_VERSION}")
                        if (env.GIT_BRANCH == 'main') {
                            dockerImage.push('latest')
                        }
                    }
                }
            }
        }
    }
}
```

---

## Rollback Strategies

### Types of Rollbacks

| Strategy | Pros | Cons | When to Use |
|----------|------|------|-------------|
| **Database Migration** | Full state control | Complex, time-consuming | Critical releases |
| **Git Revert** | Fast, auditable | Loses forward changelog | Frequent releases |
| **Docker Tag** | Instant | High risk | Ad-hoc |
| **Blue/Green** | Zero downtime | Resource-heavy | Production |

### Blue/Green Deployment Pattern

```
    ┌─────────────────────────────────────────────┐
    │            Production Traffic               │
    │                    ↓                        │
    │         ┌──────────────────┐               │
    │         │   Blue (v1.0.0)  │  ← CURRENT    │
    │         └──────────────────┘               │
    │                                              │
    │             Deploy Green (v2.0.0)            │
    │         ┌──────────────────┐               │
    │         │  Green (v2.0.0)  │  ← NEW         │
    │         └──────────────────┘               │
    │                                              │
    │         Test ──► Switch ───► If OK: shutdown │
    │                            Blue              │
    └─────────────────────────────────────────────┘
```

### Rollback in Pipeline

```groovy
stage('Deploy') {
    steps {
        script {
            def deployed = deployToCluster('green')
            if (!healthCheck()) {
                echo 'Health check failed! Rolling back...'
                deployToCluster('blue')
                error 'Deployment failed, rolled back to previous version'
            } else {
                switchTraffic('green')
            }
        }
    }
}
```

### Git-Based Rollback

```bash
# Find the bad commit
git log --oneline

# Revert the commit
git revert <bad-commit-hash>

# Push (triggers CI/CD, which will deploy fixed version)
git push origin main
```

---

## Monitoring

### Jenkins Health Monitoring

```groovy
// Pipeline health check stage
stage('Health Check') {
    steps {
        script {
            def maxRetries = 5
            def retryCount = 0
            def healthy = false
            
            while (retryCount < maxRetries && !healthy) {
                retryCount++
                def response = sh(
                    script: 'curl -s -o /dev/null -w "%{http_code}" http://app:8080/health',
                    returnStdout: true
                ).trim()
                healthy = (response == '200')
                if (!healthy) {
                    echo "Health check failed (${response}), retry ${retryCount}/${maxRetries}"
                    sleep time: 10, unit: 'SECONDS'
                }
            }
            
            if (!healthy) {
                error 'Health check failed after all retries'
            }
        }
    }
}
```

### Key Metrics to Monitor

| Metric | Alert Threshold |
|--------|----------------|
| Build Queue Length | > 5 pending builds |
| Build Duration | > 2x normal (regression) |
| Failed Build Rate | > 10% of builds |
| Agent Disk Usage | > 80% |
| Agent CPU/Memory | > 85% sustained |

### Notification Channels

```groovy
// Slack notification
post {
    failure {
        slackSend(
            channel: '#ci-alerts',
            color: 'danger',
            message: "Build FAILED: ${env.JOB_NAME} #${env.BUILD_NUMBER}"
        )
    }
    success {
        slackSend(
            channel: '#ci-alerts',
            color: 'good',
            message: "Build PASSED: ${env.JOB_NAME} #${env.BUILD_NUMBER}"
        )
    }
}

// Email notification
post {
    failure {
        emailext(
            subject: 'Build Failed: ${JOB_NAME}',
            body: 'Check ${BUILD_URL}',
            to: 'nguyenthanhkhiemvn@gmail.com'
        )
    }
}
```

---

## Summary of Best Practices

```
┌─────────────────────────────────────────────┐
│          Jenkins Best Practices             │
├─────────────────────────────────────────────┤
│ 1. Pipeline as Code (Jenkinsfile in git)   │
│ 2. Never hardcode secrets                   │
│ 3. Use Declarative Pipeline                 │
│ 4. Parallelize where possible               │
│ 5. Timeout every stage                      │
│ 6. Clean workspaces                         │
│ 7. Disable concurrent builds on branches    │
│ 8. Use labels, not agent names              │
│ 9. Run builds on agents, NOT controller     │
│ 10. Monitor queue and agent health          │
│ 11. Security scan EVERY build               │
│ 12. Version all artifacts                   │
│ 13. Keep controllers and agents updated     │
│ 14. Backup JENKINS_HOME regularly           │
│ 15. Use Blue/Green or Canary deployments    │
└─────────────────────────────────────────────┘
```

---

**Previous:** [Pipeline Explained ←](pipeline-explained.md)
**Next:** [Troubleshooting →](troubleshooting.md)
