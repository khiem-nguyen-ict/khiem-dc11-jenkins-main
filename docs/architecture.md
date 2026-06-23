# Jenkins Architecture

This document provides a deep dive into Jenkins architecture, covering concepts essential for building scalable CI/CD systems.

## Table of Contents

1. [High-Level Architecture](#high-level-architecture)
2. [Jenkins Controller (Master)](#jenkins-controller-master)
3. [Jenkins Agents (Workers)](#jenkins-agents-workers)
4. [Communication Flow](#communication-flow)
5. [Agent Types](#agent-types)
6. [Scalability](#scalability)
7. [Security Model](#security-model)

---

## High-Level Architecture

```
┌──────────────────────────────────────────────────────────────┐
│                    Jenkins Controller                         │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────────────┐  │
│  │  Job Queue  │  │   SCM       │  │   Plugin Manager    │  │
│  ├─────────────┤  ├─────────────┤  ├─────────────────────┤  │
│  │  Build      │  │  Security   │  │   User Database     │  │
│  │  Scheduler  │  │  Realm      │  │   (Credentials)     │  │
│  └──────┬──────┘  └─────────────┘  └─────────────────────┘  │
│         │                                                    │
│  ┌──────┴──────────────────────────────────────────────────┐ │
│  │              Remoting Module (JNLP / SSH / WebSocket)   │ │
│  └──────┬──────────────────────────────────────────────────┘ │
└─────────┼────────────────────────────────────────────────────┘
          │
   ┌──────┼──────────────────────────────────┐
   │      │           Agent 1                 │
   │  ┌───┴───────────────────────────────────┐│
   │  │  Build Node (Python, Node.js, etc.)   ││
   │  └───────────────────────────────────────┘│
   │                                             │
   │  ┌─────────────────────────────────────┐    │
   │  │  Docker Agent Container              │    │
   │  │  - Java Agent                        │    │
   │  │  - Docker CLI                        │    │
   │  │  - kubectl                           │    │
   │  └─────────────────────────────────────┘    │
   │                                             │
   │  ┌─────────────────────────────────────┐    │
   │  │  Kubernetes Pod Agent                │    │
   │  │  - jnlp                               │    │
   │  │  - build-tools                        │    │
   │  └─────────────────────────────────────┘    │
   └─────────────────────────────────────────────┘
```

---

## Jenkins Controller (Master)

The **Controller** is the brain of Jenkins. It is responsible for:

| Responsibility | Description |
|---------------|-------------|
| **Web UI** | Provides the web interface for administrators and users |
| **Configuration** | Stores global and system configuration |
| **Job Management** | Defines, schedules, and manages jobs/pipelines |
| **Plugin Loading** | Extends functionality through plugins |
| **Authentication** | Manages users and security |
| **Credential Storage** | Securely stores secrets and credentials |
| **Build Dispatch** | Sends builds to available agents |
| **Result Tracking** | Collects and reports build results |

### Important: Controller Should NOT Do Builds

Best practice is to keep the Controller lightweight. Never run `agent { label 'controller' }` or `agent any` for heavy builds on the Controller itself.

---

## Jenkins Agents (Workers)

**Agents** are machines that actually execute the pipeline steps. They offload work from the Controller.

### Why Use Agents?

| Benefit | Details |
|---------|---------|
| **Scalability** | Add more agents as workload increases |
| **Specialization** | Different agents for different tools (Docker, Terraform, etc.) |
| **Isolation** | Each build runs in its own environment |
| **Cost Efficiency** | Ephemeral agents can be created on demand |

### Agent Communication Methods

| Method | Protocol | Use Case |
|--------|----------|----------|
| **SSH** | SSH (TCP 22) | Permanent Linux agents, most common |
| **JNLP** | TCP Inbound (default 50000) | Windows agents, firewalled environments |
| **WebSocket** | Reverse connection | Cloud-native, Kubernetes |
| **Docker** | Container runtime | Ephemeral, containerized builds |

---

## Communication Flow

### 1. Job Trigger
```
GitHub Push → Webhook → Jenkins Controller
```

### 2. Agent Selection
```
Controller checks: "Which agent has the required label?" → Selects Agent
```

### 3. Build Execution
```
Controller sends JAR + workspace → Agent
Agent executes steps → Reports back results
```

### 4. Result Collection
```
Agent sends logs + artifacts → Controller → Stored & displayed in UI
```

---

## Agent Types

### 1. Static Agent
A permanently connected machine. Good for:
- Dedicated build servers
- Specialized hardware (e.g., GPUs)
- Development environments

### 2. Dynamic Agent (Cloud-based)
Created on demand and destroyed after use. Good for:
- Scaling CI/CD
- Kubernetes pods
- Cloud VMs (AWS, GCP, Azure)

### 3. Docker Agent
Runs inside a Docker container:

```groovy
pipeline {
    agent {
        docker {
            image 'node:20-alpine'
            args '-u root'  // Run as root (needed for some operations)
        }
    }
    stages {
        stage('Build') {
            steps {
                sh 'node --version'
            }
        }
    }
}
```

### 4. Kubernetes Pod Agent
Dynamic pods created per build:

```groovy
pipeline {
    agent {
        kubernetes {
            yaml '''
apiVersion: v1
kind: Pod
spec:
  containers:
  - name: build
    image: node:20-alpine
    command:
    - cat
    tty: true
'''
        }
    }
}
```

---

## Scalability

### Horizontal Scaling

```
                    ┌─────────────────┐
                    │ Jenkins         │
                    │ Controller      │
                    └────────┬────────┘
                             │
        ┌────────────────────┼────────────────────┐
        │                    │                    │
        ▼                    ▼                    ▼
   ┌──────────┐       ┌──────────┐       ┌──────────┐
   │ Agent 1  │       │ Agent 2  │       │ Agent 3  │
   │ (Linux)  │       │(Windows)│       │ (K8s)    │
   └──────────┘       └──────────┘       └──────────┘
```

### Vertical Scaling
- Increase Controller resources (CPU, RAM)
- Use faster storage (SSD for JENKINS_HOME)

### Best Practices for Scale

1. **Limit Concurrency**: Set `executor` count per agent
2. **Use Labels**: Organize agents by capability
3. **Monitor**: Track queue length, agent utilization
4. **Ephemeral**: Prefer dynamic over static agents

---

## Security Model

### Authentication Levels

| Level | Description |
|-------|-------------|
| **None** | No security (never use in production) |
| **Jenkins' own user DB** | Simple, no external dependency |
| **LDAP** | Integrate with corporate directory |
| **OAuth2 / OIDC** | Modern SSO (GitHub, Google, Okta) |

### Authorization

- **Matrix-based security**: Fine-grained per-user/group permissions
- **Role-based**: Project-based and global roles
- **Project-based**: Per-folder permissions

### Best Practices

```bash
# 1. Never expose Jenkins directly to the internet
# 2. Always use HTTPS (reverse proxy or Jenkins built-in)
# 3. Enable CSRF protection
# 4. Use credentials plugin for all secrets
# 5. Audit with "Matrix-based security"
# 6. Keep Jenkins and all plugins updated
```

---

## Summary

Understanding Jenkins architecture is crucial for:
1. **Troubleshooting** - Knowing where failures occur
2. **Scaling** - Designing for growth
3. **Security** - Implementing proper access controls
4. **Performance** - Optimizing build times

---

**Next:** [Pipeline Explained →](pipeline-explained.md)
