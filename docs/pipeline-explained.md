# Pipeline Explained

This document covers Jenkins Pipeline fundamentals - the backbone of every CI/CD process.

## Table of Contents

1. [What is Pipeline as Code?](#what-is-pipeline-as-code)
2. [Declarative vs Scripted](#declarative-vs-scripted)
3. [Pipeline Syntax Structure](#pipeline-syntax-structure)
4. [Stages and Steps](#stages-and-steps)
5. [Directives](#directives)
6. [Environment Variables](#environment-variables)
7. [Credentials Management](#credentials-management)
8. [Shared Libraries](#shared-libraries)

---

## What is Pipeline as Code?

**Pipeline as Code** defines your entire CI/CD process in a version-controlled file called `Jenkinsfile`.

```groovy
// Jenkinsfile in your repository
// ✅ Version controlled
// ✅ Code reviewable
// ✅ Testable
// ✅ Reusable
```

### Benefits Over UI Configurations

| Feature | UI Configured Pipeline | Pipeline as Code |
|---------|----------------------|------------------|
| **Version Control** | ❌ No | ✅ Yes |
| **Code Review** | ❌ No | ✅ Yes (via Pull Request) |
| **Disaster Recovery** | ❌ Manual | ✅ Git |
| **Audit Trail** | ⚠️ Limited | ✅ Full git history |
| **Collaboration** | ❌ Difficult | ✅ Easy sharing |

---

## Declarative vs Scripted

### Declarative Pipeline (Recommended)

A more structured, opinionated syntax that enforces best practices.

```groovy
pipeline {
    agent any
    options { timeout(time: 1, unit: 'HOURS') }
    environment { MY_VAR = 'value' }
    stages {
        stage('Build') {
            steps { echo 'Building...' }
        }
    }
    post {
        always { echo 'Done!' }
    }
}
```

**Characteristics:**
- Rigid structure (stages required)
- Easier to read and maintain
- Better error messages
- Enforces block structure

### Scripted Pipeline (Advanced)

A more flexible, Groovy-based DSL for complex logic.

```groovy
node {
    stage('Build') {
        echo 'Building...'
    }
    if (env.BRANCH_NAME == 'main') {
        stage('Deploy') {
            echo 'Deploying...'
        }
    }
}
```

**Characteristics:**
- More flexible logic
- Groovy-native constructs
- Harder to maintain at scale
- Better for complex conditionals

### Comparison Table

| Aspect | Declarative | Scripted |
|--------|------------|----------|
| **Syntax** | Structured blocks | Groovy code |
| **Readability** | High | Medium |
| **Flexibility** | Medium | High |
| **Error Messages** | Clear | Debug-heavy |
| **Best For** | Most pipelines | Complex logic |
| **Jenkinsfile** | `pipeline { }` | `node { }` |

---

## Pipeline Syntax Structure

### Complete Structure

```groovy
// Option 1: Declarative
pipeline {
    agent any                           // Where to run
    agent { docker 'image:tag' }        // Docker-specific agent
    
    environment {                        // Global env vars
        VAR = 'value'
    }
    
    options {                            // Pipeline options
        timeout(time: 1, unit: 'MINUTES')
        retry(3)
    }
    
    parameters {                         // Input parameters
        string(name: 'ENV', defaultValue: 'dev')
    }
    
    triggers {                           // Auto triggers
        cron('H */4 * * *')
        githubPush()
    }
    
    stages {                             // Pipeline stages ⭐
        stage('Stage 1') {
            agent any                    // Stage-specific agent
            when {                        // Conditional execution
                branch 'main'
            }
            environment {                 // Stage env vars
                STAGE_VAR = 'local'
            }
            options {
                timeout(time: 5)
            }
            steps {                       // What to execute ⭐
                echo 'Hello World'
                sh 'npm install'
            }
            post {                        // Post-stage actions
                always { archiveArtifacts() }
                success { slackSend() }
            }
        }
    }
    
    post {                               // Global post-actions
        always { cleanWs() }
        success { echo 'Success!' }
        failure { echo 'Failed!' }
    }
}
```

---

## Stages and Steps

### Stages

Stages group related work into logical phases:

```groovy
stages {
    // Ordered sequence of stages
    stage('Checkout')   { steps { ... } }
    stage('Build')      { steps { ... } }
    stage('Test')       { steps { ... } }
    stage('Package')    { steps { ... } }
    stage('Deploy')     { steps { ... } }
}
```

### Steps

Steps are the actual commands executed:

```groovy
stage('Build') {
    steps {
        // Built-in steps
        echo 'Hello from Jenkins'
        
        // Shell commands
        sh 'npm install'
        bat 'dir'           // Windows only
        
        // Git operations
        checkout scm
        
        // Script block (for complex logic)
        script {
            def result = sh(script: 'echo hi', returnStdout: true)
            echo "Result: ${result}"
        }
        
        // Archive artifacts
        archiveArtifacts artifacts: '**/target/*.jar'
        
        // Publish test results
        junit '**/junit-*.xml'
    }
}
```

---

## Directives

### `when`

Conditionally execute a stage:

```groovy
stage('Deploy to Production') {
    when {
        branch 'main'                    // Only on main branch
        tag "v*"                         // Only on v* tags
        environment name: 'DEPLOY_ENV', value: 'prod'
        expression { return params.DEPLOY }  // Groovy expression
        not { branch 'feature/*' }       // Negation
        anyOf {
            branch 'main'
            branch 'release/*'
        }
        allOf {
            branch 'main'
            environment name: 'DEPLOY_ENV', value: 'staging'
        }
    }
    steps {
        echo 'Deploying to production...'
    }
}
```

### `parallel`

Run stages in parallel:

```groovy
stage('Testing') {
    parallel {
        stage('Unit Tests') {
            steps {
                sh 'npm test:unit'
            }
        }
        stage('Integration Tests') {
            steps {
                sh 'npm test:integration'
            }
        }
        stage('Security Scan') {
            steps {
                sh 'npm audit'
            }
        }
    }
}
```

### Timeout

Prevent hung builds:

```groovy
stage('Build') {
    options {
        timeout(time: 10, unit: 'MINUTES')
    }
    steps {
        sh './very-long-build.sh'
    }
}
```

---

## Environment Variables

### Types of Environment Variables

| Type | Scope | Definition |
|------|-------|-----------|
| **Global** | Entire pipeline | `environment { VAR = 'value' }` in `pipeline` |
| **Stage** | Single stage | `environment { VAR = 'value' }` in `stage` |
| **Step** | Single step | `.env` file or `sh 'export VAR=val'` |
| **Built-in** | Automatic | `BUILD_NUMBER`, `JOB_NAME`, `GIT_COMMIT`, etc. |

### Built-in Variables

| Variable | Description | Example Value |
|----------|-------------|---------------|
| `BUILD_NUMBER` | Current build number | `42` |
| `JOB_NAME` | Name of the job | `khiem-dc11-jenkins` |
| `WORKSPACE` | Workspace path | `/var/lib/jenkins/workspace/...` |
| `NODE_NAME` | Agent node name | `master` or `agent-1` |
| `BUILD_URL` | Build URL | `http://jenkins/job/xyz/42/` |
| `GIT_COMMIT` | Commit hash | `abc123...` |
| `GIT_BRANCH` | Git branch | `main` |
| `BUILD_STATUS` | Build result | `SUCCESS` or `FAILURE` |

### Using Environment Variables

```groovy
pipeline {
    environment {
        APP_NAME = 'my-app'
    }
    stages {
        stage('Deploy') {
            environment {
                DEPLOY_ENV = 'staging'  // Overrides or extends global
            }
            steps {
                // Direct usage
                sh '''
                    echo "Deploying ${APP_NAME} to ${DEPLOY_ENV}"
                    docker build -t ${APP_NAME} .
                '''
                
                // In steps that accept parameters
                echo "Build #${BUILD_NUMBER}"
            }
        }
    }
}
```

---

## Credentials Management

### NEVER Hardcode Secrets!

```groovy
// ❌ NEVER DO THIS
environment {
    DOCKER_PASSWORD = 'my-secret-password'
}

// ✅ DO THIS
environment {
    DOCKER_PASSWORD = credentials('dockerhub-credentials')
}
```

### Credentials Type

| Type | Use Case |
|------|----------|
| **Secret text** | API keys, tokens |
| **Username & Password** | Docker registry, database |
| **SSH Key** | Git, server access |
| **Certificate** | TLS/SSL |
| **File** | SSH keys, config files |

### Usage Examples

```groovy
pipeline {
    agent any
    environment {
        // Secret text
        API_KEY = credentials('github-api-token')
        
        // Username and password
        DOCKERHUB_CREDS = credentials('dockerhub-credentials')
        DOCKER_USERNAME = "${DOCKERHUB_CREDS_USR}"
        DOCKER_PASSWORD = "${DOCKERHUB_CREDS_PSW}"
        
        // SSH key
        SSH_CREDS = credentials('deploy-ssh-key')
        SSH_KEY = "${SSH_CREDS}"
    }
    stages {
        stage('Git Operations') {
            steps {
                git branch: 'main',
                    credentialsId: 'github-credentials',
                    url: 'https://github.com/...'
            }
        }
        stage('Docker Push') {
            steps {
                script {
                    docker.withRegistry('', DOCKERHUB_CREDS) {
                        def image = docker.build('myapp')
                        image.push()
                    }
                }
            }
        }
        stage('SSH Deploy') {
            steps {
                sshagent(['deploy-ssh-key']) {
                    sh '''
                        ssh deploy@server.com "kubectl apply -f manifest.yaml"
                    '''
                }
            }
        }
        stage('Secret Text') {
            steps {
                withCredentials([string(credentialsId: 'api-key', variable: 'API_KEY')]) {
                    sh '''
                        curl -H "Authorization: Bearer ${API_KEY}" \
                             https://api.example.com/deploy
                    '''
                }
            }
        }
    }
}
```

### With Credentials Binding

```groovy
// For non-Docker steps that need credentials
withCredentials([[$class: 'UsernamePasswordMultiBinding',
                  credentialsId: 'my-credentials',
                  usernameVariable: 'USERNAME',
                  passwordVariable: 'PASSWORD']]) {
    sh '''
        echo "User: $USERNAME, Pass: $PASSWORD"
    '''
}
```

---

## Shared Libraries

Shared Libraries allow you to define common pipeline code **once** and reuse it across **multiple projects**.

### Why Shared Libraries?

```
Without libraries:              With libraries:
┌─────────────────┐            ┌─────────────────┐
│ Project A       │            │ Project A       │
│ ┌─────────────┐ │            │ ┌─────────────┐ │
│ │ Checkout    │ │            │ │ checkout()  │ │──┐
│ │ Lint        │ │            │ │ dockerBuild()│ │  │         ┌─────────────┐
│ │ Build       │ │            │ │ deploy()    │ │  │────────▶│ Shared Lib  │
│ │ Deploy      │ │            │ └─────────────┘ │  │         │  (git repo) │
│ └─────────────┘ │            └─────────────────┘  │         └─────────────┘
│                 │                                   │
│ Project B       │                                   │
│ ┌─────────────┐ │                                   │
│ │ Checkout    │ │────────┐                          │
│ │ Lint        │ │        │                          │
│ │ Build       │ │        └──────────────────────────┘
│ │ Deploy      │ │
│ └─────────────┘ │
└─────────────────┘
```

### Directory Structure

```
shared-lib/
└── src/
    └── org/
        └── devops/
            ├── BuildUtils.groovy     // vars/
            └── DeploymentUtils.groovy
└── vars/
    ├── checkout.groovy            // Global variable (function)
    └── dockerBuild.groovy
```

### Defining a Shared Library Function

```groovy
// File: vars/dockerBuild.groovy
def call(String imageName, String tag) {
    docker.build("${imageName}:${tag}").inside {
        sh "echo Running inside ${imageName}:${tag}"
    }
    return docker.image("${imageName}:${tag}")
}
```

### Using in Jenkinsfile

```groovy
@Library('my-shared-lib') _

pipeline {
    agent any
    stages {
        stage('Build') {
            steps {
                dockerBuild('myapp', 'latest')
            }
        }
    }
}
```

### Defining a Custom Step

```groovy
// File: src/org/devops/BuildTools.groovy
package org.devops

class BuildTools implements Serializable {
    def steps
    
    BuildTools(steps) {
        this.steps = steps
    }
    
    def buildAndTest() {
        steps.sh 'npm install'
        steps.sh 'npm test'
    }
    
    def deploy(String env) {
        steps.sh "deploy-to-${env}"
    }
}
```

### Using Custom Step Class

```groovy
@Library('my-shared-lib') _

pipeline {
    agent any
    stages {
        stage('Build') {
            steps {
                script {
                    def buildTools = new org.devops.BuildTools(this)
                    buildTools.deploy('staging')
                }
            }
        }
    }
}
```

---

## Summary

- **Declarative pipelines** = Structured, easier to maintain (recommended for most cases)
- **Scripted pipelines** = Flexible, for complex logic
- Use `environment` for variables, `credentials()` for secrets
- Shared Libraries = DRY (Don't Repeat Yourself) principle
- Always version control your `Jenkinsfile`

---

**Next:** [Best Practices →](best-practices.md)
