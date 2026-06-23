# 🚀 khiem-dc11-jenkins

**Complete Educational DevOps Learning Project using Jenkins**

> Transform your understanding of CI/CD, Infrastructure Automation, and DevOps best practices through hands-on examples.

---

## 📚 Table of Contents

- [Overview](#overview)
- [Learning Objectives](#learning-objectives)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Installation](#installation)
- [Running Jenkins](#running-jenkins)
- [Pipeline Examples](#pipeline-examples)
- [Common Commands](#common-commands)
- [Troubleshooting](#troubleshooting)
- [Contributing](#contributing)
- [References](#references)

---

## 📖 Overview

This repository is a **complete, production-ready Jenkins learning platform**. It is designed to take you from a beginner to an intermediate DevOps practitioner by covering:

| Topic | Difficulty |
|-------|-----------|
| Jenkins Fundamentals | Beginner |
| Pipeline as Code | Beginner |
| Docker Integration | Intermediate |
| Terraform Pipeline | Intermediate |
| GitHub Webhooks | Intermediate |
| Production Best Practices | Advanced |

### What is Jenkins?

**Jenkins** is an open-source automation server used to automate parts of software development related to building, testing, and deploying, facilitating continuous integration and continuous delivery (CI/CD).

### Why CI/CD Matters

```
CI (Continuous Integration)  →  Automated building & testing
CD (Continuous Delivery)     →  Automated deployment to staging
CD (Continuous Deployment)   →  Automated deployment to production
```

**Benefits:**
- 🐛 Catch bugs early (shift-left testing)
- ⚡ Faster release cycles
- 👥 Better collaboration (merge conflicts → resolved quickly)
- 📈 Improved code quality
- 🔄 Automated, repeatable deployments

---

## 🎯 Learning Objectives

By completing this project, you will be able to:

- [ ] Explain Jenkins architecture (Controller + Agents)
- [ ] Write Declarative and Scripted pipelines
- [ ] Integrate Jenkins with GitHub using webhooks
- [ ] Build Docker images in pipelines
- [ ] Run Terraform in CI/CD
- [ ] Manage secrets and credentials securely
- [ ] Implement security scanning in pipelines
- [ ] Set up email notifications
- [ ] Use Jenkins Shared Libraries
- [ ] Debug and troubleshoot common Jenkins issues

---

## 🏗️ Architecture

### Jenkins Architecture Overview

```mermaid
graph LR
    Developer --> GitHub
    GitHub --> Jenkins_Controller
    Jenkins_Controller --> Jenkins_Agent1[Build Agent]
    Jenkins_Controller --> Jenkins_Agent2[Docker Agent]
    Jenkins_Controller --> Jenkins_Agent3[Test Agent]
    Jenkins_Agent1 --> Docker_Registry[Docker Registry]
    Jenkins_Agent2 --> Server[Production Server]
    Jenkins_Agent3 --> Database[(Database)]
```

### CI/CD Pipeline Flow

```mermaid
graph LR
    A[Code Commit] --> B[GitHub Webhook]
    B --> C[Jenkins Trigger]
    C --> D[Checkout]
    D --> E[Lint]
    E --> F[Unit Test]
    F --> G[Security Scan]
    G --> H[Build]
    H --> I[Dockerize]
    I --> J[Deploy]
    J --> K[Notify]
    K --> L[✅ Done]
```

### Key Components

| Component | Description |
|-----------|-------------|
| **Jenkins Controller** | The master node that manages the pipeline and distributes tasks |
| **Jenkins Agents** | Worker nodes that execute the actual pipeline steps |
| **Pipeline** | A series of steps/code that defines the entire CI/CD process |
| **Jenkinsfile** | The file that defines your pipeline as code (version-controlled) |
| **Webhooks** | GitHub feature to trigger Jenkins builds on push/PR events |
| **Credentials** | Secure storage for secrets (passwords, tokens, SSH keys) |

---

## 📋 Prerequisites

### Required Software

| Software | Version | Purpose |
|----------|---------|---------|
| Jenkins | LTS (2.460+) | CI/CD Server |
| Java | 11 or 17 | Required to run Jenkins |
| Docker | 24+ | Containerization |
| Docker Compose | 2+ | Service orchestration |
| Git | 2.40+ | Version control |
| Terraform | 1.5+ | Infrastructure as Code |
| Node.js | 20+ | JavaScript runtime |
| npm | 10+ | Package manager |

### Required Accounts

- [GitHub](https://github.com) - For code hosting and webhooks
- [Docker Hub](https://hub.docker.com) - For Docker image registry

---

## 🔧 Installation

### Option A: Docker Compose (Recommended for Beginners)

1. **Clone this repository**
   ```bash
   git clone https://github.com/khiem-nguyen-ict/khiem-dc11-jenkins.git
   cd khiem-dc11-jenkins
   ```

2. **Start Jenkins and required services**
   ```bash
   docker-compose up -d
   ```

3. **Get the initial admin password**
   ```bash
   docker-compose exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword
   ```

4. **Open Jenkins in your browser**
   ```
   http://localhost:8080
   ```

### Option B: Local Installation

1. **Install Jenkins on macOS**
   ```bash
   brew install jenkins-lts
   ```

2. **Start Jenkins**
   ```bash
   brew services start jenkins-lts
   ```

3. **Access Jenkins**
   ```
   http://localhost:8080
   ```

### Option C: Using the Setup Script

```bash
chmod +x scripts/setup.sh
./scripts/setup.sh
```

---

## 🚀 Running Jenkins

### Initial Setup Wizard

1. **Unlock Jenkins** - Enter the initial admin password
2. **Install Plugins** - Select "Install suggested plugins"
3. **Create Admin User** - Set up your admin credentials
4. **Instance Configuration** - Set Jenkins URL

### Required Plugins

Install these plugins via **Manage Jenkins → Plugins → Available plugins**:

| Plugin | Purpose |
|--------|---------|
| Pipeline | Core pipeline support |
| Docker Pipeline | Docker integration in pipelines |
| Git | Git repository support |
| GitHub | GitHub integration |
| GitHub Branch Source | Multibranch pipeline support |
| Email Extension | Email notifications |
| Credentials Binding | Secure credential injection |
| Terraform | Terraform integration |
| Blue Ocean | Modern pipeline visualizer |
| Warnings Next Generation | Static analysis aggregation |

---

## 📂 Repository Structure

```
.
├── README.md                    # This file - comprehensive guide
├── LICENSE                      # MIT License
├── Jenkinsfile                  # Main production pipeline
├── docker-compose.yml           # Docker Compose for Jenkins
├── .env.example                 # Environment variables template
│
├── docs/                        # Educational documentation
│   ├── architecture.md          # Jenkins architecture deep dive
│   ├── pipeline-explained.md    # Pipeline concepts explained
│   ├── troubleshooting.md       # Common issues and solutions
│   └── best-practices.md        # DevOps best practices
│
├── examples/                    # Progressive pipeline examples
│   ├── simple-pipeline/         # Example 1: Basic CI
│   ├── multibranch-pipeline/    # Example 2: Multi-branch
│   ├── docker-build/            # Example 3: Docker CI/CD
│   └── deployment-pipeline/     # Example 4: Production deployment
│
├── scripts/                     # Automation scripts
│   ├── setup.sh                 # Environment setup script
│   ├── cleanup.sh               # Cleanup script
│   └── healthcheck.sh           # Health check script
│
└── images/                      # Architecture diagrams
```

---

## 🔄 Pipeline Examples

### Example 1: Simple Pipeline

**Location:** `examples/simple-pipeline/Jenkinsfile`

The simplest pipeline that demonstrates the core CI workflow:

```groovy
pipeline {
    agent any
    stages {
        stage('Checkout') {
            steps { checkout scm }
        }
        stage('Build') {
            steps { sh 'npm install' }
        }
        stage('Test') {
            steps { sh 'npm test' }
        }
        stage('Package') {
            steps { sh 'npm run build' }
        }
    }
}
```

**What you'll learn:** Basic pipeline structure, `checkout scm`, running shell commands.

---

### Example 2: Multi-Branch Pipeline

**Location:** `examples/multibranch-pipeline/Jenkinsfile`

Automatically creates pipelines for all branches in your repository:

```groovy
// Branch-specific configuration
// - feature/* → Run tests only
// - develop → Run tests + build Docker image
// - main/release/* → Full pipeline + deploy to staging
// - master → Full pipeline + deploy to production
```

**What you'll learn:** Branch filtering, environment-based deployment, PR triggers.

---

### Example 3: Docker Build Pipeline

**Location:** `examples/docker-build/Jenkinsfile`

Build, test, and push Docker images:

```groovy
stage('Docker Build') {
    steps {
        script {
            dockerImage = docker.build("${IMAGE_NAME}:${BUILD_NUMBER}")
        }
    }
}
stage('Docker Push') {
    steps {
        script {
            docker.withRegistry('', DOCKER_CREDENTIALS_ID) {
                dockerImage.push()
                dockerImage.push('latest')
            }
        }
    }
}
```

**What you'll learn:** `docker.build()`, `withRegistry()`, image tagging strategies.

---

### Example 4: Production Deployment Pipeline

**Location:** `examples/deployment-pipeline/Jenkinsfile`

Full production-grade pipeline with rollback:

```groovy
stage('Deploy') {
    steps {
        script {
            sh '''
                ssh ${DEPLOY_USER}@${DEPLOY_HOST} "
                    docker pull ${IMAGE_NAME}:${BUILD_NUMBER} &&
                    docker-compose up -d --force-recreate
                "
            '''
        }
    }
}
```

**What you'll learn:** SSH deployment, rollback strategies, health checks, notifications.

---

## 🛠️ Common Commands

### Setup Script
```bash
# Full environment setup
./scripts/setup.sh

# Health check Jenkins server
./scripts/healthcheck.sh

# Clean up workspace and artifacts
./scripts/cleanup.sh
```

### Docker Compose
```bash
# Start all services
docker-compose up -d

# View logs
docker-compose logs -f jenkins

# Stop services
docker-compose down

# Restart Jenkins
docker-compose restart jenkins
```

### Terraform Commands (Used in Pipelines)
```bash
# Format code
terraform fmt -recursive

# Initialize
terraform init -backend-config="..."

# Validate
terraform validate

# Plan
terraform plan -out=tfplan

# Apply
terraform apply tfplan

# Destroy
terraform destroy -auto-approve
```

### Git & GitHub
```bash
# Add webhook (GitHub → Jenkins)
# Goes to: Repo Settings → Webhooks → Add webhook
# URL: http://<your-jenkins>:8080/github-webhook/

# Test connection
curl -I http://<jenkins-url>:8080/
```

---

## 🔧 Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for detailed solutions.

### Quick Fixes

| Problem | Solution |
|---------|----------|
| Jenkins won't start | Check Java version: `java -version` (needs 11+) |
| Agent won't connect | Verify SSH keys, firewall, port 22 |
| Docker permission denied | Add user to docker group: `sudo usermod -aG docker $USER` |
| Pipeline syntax error | Use Snippet Generator in Jenkins (Pipeline Syntax) |
| GitHub webhook not firing | Check payload URL, token, and Jenkins logs |
| Credential not found | Verify credential ID in Jenkins → Credentials |

---

## 📚 Documentation

| Document | Description |
|----------|-------------|
| [Architecture](docs/architecture.md) | Jenkins Controller & Agent architecture |
| [Pipeline Explained](docs/pipeline-explained.md) | Declarative vs Scripted pipelines |
| [Troubleshooting](docs/troubleshooting.md) | Common issues and solutions |
| [Best Practices](docs/best-practices.md) | Production-ready DevOps practices |

---

## 🤝 Contributing

1. **Fork** the repository
2. **Create** a feature branch (`git checkout -b feature/amazing-pipeline`)
3. **Commit** your changes (`git commit -m 'Add: new pipeline example'`)
4. **Push** to the branch (`git push origin feature/amazing-pipeline`)
5. **Open** a Pull Request

### Contribution Guidelines

- Follow existing code style and conventions
- Add comments explaining what things do and why
- Test your Jenkinsfile before committing
- Update documentation for new features
- Keep changes focused and minimal

---

## 👤 Author

**Khiem Nguyen**

DevOps & Full-Stack Engineer

- 📧 Email: nguyenthanhkhiemvn@gmail.com
- 🐙 GitHub: [https://github.com/khiem-nguyen-ict](https://github.com/khiem-nguyen-ict)
- 💼 LinkedIn: [https://www.linkedin.com/in/nguyenthanhkhiemvn/](https://www.linkedin.com/in/nguyenthanhkhiemvn/)

---

## 📜 License

This project is licensed under the **MIT License** - see the [LICENSE](LICENSE) file for details.

```
MIT License
Copyright (c) 2026 Khiem Nguyen
```

---

## 📖 References

- [Jenkins Official Documentation](https://www.jenkins.io/doc/)
- [Pipeline Syntax Reference](https://www.jenkins.io/doc/book/pipeline/syntax/)
- [Docker Official Docs](https://docs.docker.com/)
- [Terraform Documentation](https://developer.hashicorp.com/terraform/docs)
- [GitHub Actions vs Jenkins](https://www.jenkins.io/doc/pipeline/steps/github_branch_source/)
- [The DevOps Handbook](https://itrevolution.com/product/the-devops-handbook/)

---

## 🌟 Show Your Support

If this project helped you learn Jenkins and DevOps:

- ⭐ **Star** the repository
- 🍴 **Fork** and build your own
- 📢 **Share** with friends and colleagues
- 💬 **Open issues** for questions or improvements

---

<p align="center">
  Built with ❤️ for the DevOps Community
</p>

<p align="center">
  <a href="../">Back to Top ⬆</a>
</p>
