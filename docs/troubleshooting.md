# Troubleshooting Guide

This guide covers common issues encountered when working with Jenkins and how to resolve them.

## Table of Contents

1. [Jenkins Not Starting](#jenkins-not-starting)
2. [Agent Connection Failures](#agent-connection-failures)
3. [Docker Permission Issues](#docker-permission-issues)
4. [Pipeline Syntax Errors](#pipeline-syntax-errors)
5. [Credential Configuration Problems](#credential-configuration-problems)
6. [GitHub Webhook Failures](#github-webhook-failures)
7. [Build Failures](#build-failures)
8. [Plugin Issues](#plugin-issues)
9. [Performance Issues](#performance-issues)

---

## Jenkins Not Starting

### Symptoms
- Jenkins doesn't start
- Browser shows "Connection Refused" at `localhost:8080`
- Docker container keeps restarting

### Solutions

| Problem | Cause | Fix |
|---------|-------|-----|
| `java.lang.OutOfMemoryError` | Not enough RAM | Add `JAVA_OPTS: "-Xmx2g -Xms1g"` to Jenkins config |
| Port 8080 in use | Another process using port | `lsof -ti:8080 \| xargs kill -9` or use port 8081 |
| Plugin dependency issues | Corrupted plugin | Delete plugin, restart Jenkins |
| JENKINS_HOME permission issues | Wrong file permissions | `chown -R jenkins:jenkins $JENKINS_HOME` |

### Diagnostic Commands

```bash
# Check if Jenkins process is running
ps aux | grep jenkins

# Check port usage
lsof -ti:8080

# Check Jenkins logs
tail -f /var/log/jenkins/jenkins.log

# Docker container logs
docker logs jenkins --tail 50

# Check disk space (build up can cause failures)
df -h
```

---

## Agent Connection Failures

### Symptoms
- Agent shows "Offline" in UI
- Builds queue forever
- Connection timeout errors

### Solutions

| Problem | Cause | Fix |
|---------|-------|-----|
| SSH Agent disconnected | SSH key not configured | Add private key to Jenkins credentials |
| Firewall blocking | Ports not open | Open SSH (22) or JNLP (50000) |
| Agent JAR missing | Agent not started correctly | Re-download agent from Controller UI |
| DNS resolution | Hostname not resolving | Use IP address instead of hostname |

### SSH Agent Setup Checklist

```bash
# 1. Verify SSH is running on agent machine
sudo systemctl status sshd

# 2. Check Jenkins user can SSH
su - jenkins "ssh -i /path/to/key jenkins@agent-host"

# 3. Add agent host key to known_hosts
ssh-keyscan agent-host >> ~/.ssh/known_hosts

# 4. Test connection from Controller
ssh -i key.pem jenkins@agent-ip "echo connected"

# 5. Verify agent.jar download
# Go to: http://<jenkins>:8080/computer/<agent-name>/ → Download agent.jar
```

---

## Docker Permission Issues

### Symptoms
- `Got permission denied while trying to connect to the Docker daemon socket`
- `Cannot connect to the Docker daemon`
- Agent can't build or push Docker images

### Solutions

#### On Linux

```bash
# Add Jenkins user to docker group
sudo usermod -aG docker jenkins

# Restart Docker daemon and Jenkins
sudo systemctl restart docker
sudo systemctl restart jenkins

# Verify
sudo -u jenkins docker ps
```

#### On macOS (Docker Desktop)

```bash
# Ensure Docker socket is shared
# Docker Desktop → Settings → Resources → Advanced
# Enable "Allow default Docker socket"

# Or use named pipe
export DOCKER_HOST=unix:///var/run/docker.sock
```

#### In Jenkinsfile

```groovy
// If agent is already running with Docker:
stage('Build Docker') {
    agent { docker { image 'docker:24-dind' args '--privileged' } }
    steps {
        sh 'docker info'  // Should work now
    }
}
```

---

## Pipeline Syntax Errors

### Common Syntax Errors

| Error | Cause | Fix |
|-------|-------|-----|
| `No such DSL method` | Wrong step name | Check [Pipeline Steps Reference](https://www.jenkins.io/doc/pipeline/steps/) |
| `Expecting "}"` | Missing closing brace | Validate with Jenkins Pipeline Linter |
| `Missing required argument` | Required parameter missing | Check step parameter list |
| `IllegalArgumentException` | Invalid parameter value | Check data type (string vs int) |

### Debugging Steps

```groovy
// 1. Enable verbose error messages
options {
    buildDiscarder(logRotator(numToKeepStr: '10'))
    timestamps()  // Adds timestamps to console output
}

// 2. Print all variables for debugging
stage('Debug') {
    steps {
        script {
            echo "Build Number: ${BUILD_NUMBER}"
            echo "Branch: ${env.BRANCH_NAME}"
            echo "Workspace: ${WORKSPACE}"
            echo "All Env:\n${env.collect { k, v -> "${k}: ${v}" }.join('\n')}"
        }
    }
}

// 3. Use script block for complex logic
stage('Complex') {
    steps {
        script {
            // This runs in Groovy context
            def result = sh(script: 'echo hi', returnStdout: true).trim()
            echo "Captured: '${result}'"
        }
    }
}
```

### Use the Snippet Generator

Jenkins has a built-in **Snippet Generator**:
- Go to: **Pipeline** → **Pipeline Syntax** → **Snippet Generator**
- Select your step, fill parameters
- Generate code to paste into Jenkinsfile

---

## Credential Configuration Problems

### Symptoms
- `Credentials not found`
- `Authentication failed`
- `401 Unauthorized`

### Solutions

```groovy
// ❌ WRONG: Using raw string
environment {
    PASSWORD = 'hardcoded-secret'  // NEVER do this!
}

// ✅ CORRECT: Using credentials()
environment {
    PASSWORD = credentials('my-credential-id')
}

// ✅ CORRECT: Using withCredentials
withCredentials([string(credentialsId: 'api-key', variable: 'API_KEY')]) {
    sh "curl -H \"Authorization: Bearer ${API_KEY}\" ..."
}
```

### Credential Setup Checklist

1. **Go to**: Jenkins → **Credentials** → **System** → **Global credentials**
2. **Add Credentials**:
   - Kind: `Secret text` / `Username and password` / `SSH Username with private key`
   - ID: `my-credential-id` (use this in Jenkinsfile)
   - Secret: Your actual token/password/key

3. **Verify in Pipeline**:
```groovy
// The credential ID in Jenkinsfile MUST match
DOCKERHUB_CREDS = credentials('dockerhub-credentials')
// 'dockerhub-credentials' must be the ID you set in Jenkins UI
```

---

## GitHub Webhook Failures

### Symptoms
- Build not triggered on GitHub push
- Webhook delivery fails in GitHub
- `403 Forbidden` or `404 Not Found` in GitHub

### Diagnosis Flowchart

```
GitHub pushes code
        │
        ▼
Does GitHub send the webhook?
    Yes → Check Jenkins logs at: /github-webhook/
    No  → Verify webhook URL in GitHub settings
        │
        ▼
Is Jenkins receiving the webhook?
    Yes → Check Jenkins job is configured for webhooks
    No  → Check firewall / port forwarding
        │
        ▼
Does the job trigger correctly?
    No  → Check branch specification in job config
```

### Fix Steps

1. **Correct GitHub Webhook URL**:
   ```
   http://<jenkins-host>:8080/github-webhook/
   ```

2. **Content Type**: `application/json` (not `application/x-www-form-urlencoded`)

3. **Secret**: Use a shared token for validation

4. **Jenkins Side**:
   ```groovy
   triggers {
       githubPush()
   }
   ```

5. **Job Configuration**: Install **GitHub Branch Source Plugin** for auto-discovery

6. **Check Jennykins Logs**:
   ```bash
   docker logs jenkins | grep -i webhook
   # or
   tail -f /var/log/jenkins/jenkins.log | grep github
   ```

---

## Build Failures

### Common Build Failures

| Error | Cause | Solution |
|-------|-------|----------|
| `npm ERR!` | Node.js not installed | Use Node image or install on agent |
| `terraform: command not found` | Terraform not in PATH | Install Terraform or use `tf` Docker image |
| `No such file or directory` | Wrong workspace path | Verify workspace path, use `WORKSPACE` variable |
| `git not found` | Git not installed | Use `node:latest` image or install git |
| `Cannot connect to Docker` | Docker not available | Run agent with `docker` group |

### Debugging Tips

```groovy
pipeline {
    agent any
    stages {
        stage('Pre-flight Check') {
            steps {
                // Print diagnostic info
                sh '''
                    echo "=== ENVIRONMENT ==="
                    env
                    echo "=== TOOLS ==="
                    which node || echo "No node"
                    which python3 || echo "No python3"
                    which terraform || echo "No terraform"
                    which docker || echo "No docker"
                    echo "=== DISK ==="
                    df -h
                '''
            }
        }
    }
}
```

---

## Plugin Issues

### Symptoms
- `ClassNotFoundException`
- `No such DSL method`
- Plugin not appearing in UI

### Solutions

| Problem | Fix |
|---------|-----|
| Plugin loading failure | Update the plugin, restart Jenkins |
| Dependency conflict | Install missing dependency |
| Pipeline steps not found | Install **Pipeline** plugin |
| Blue Ocean not working | Install **Blue Ocean** plugin |

### Useful Plugin Commands

```bash
# List installed plugins
docker exec jenkins ls /var/jenkins_home/plugins/

# List plugin versions
docker exec jenkins cat /var/jenkins_home/plugins/*.jpi | head -20

# Check plugin dependencies
cat /var/jenkins_home/plugins/PIPELINE_MODEL_API/META-INF/MANIFEST.MF
```

---

## Performance Issues

### Symptoms
- Slow builds
- Long queue times
- Agent idle time

### Solutions

```groovy
// 1. Reduce artifacts
archiveArtifacts artifacts: 'build/output.jar'  // Specific, not **/*

// 2. Use caching
stage('Install') {
    agent { docker { image 'node:20-alpine' } }
    steps {
        sh '''
            npm ci --cache .npm-cache
        '''
    }
}

// 3. Use shallow clone
checkout([$class: 'GitSCM',
    branches: [[name: '*/main']],
    extensions: [[$class: 'CloneOption', noTags: true, shallow: true, depth: 1]],
    userRemoteConfigs: [[url: 'https://github.com/...']]
])

// 4. Parallel stages
stage('Tests') {
    parallel {
        stage('Unit') { steps { sh 'npm run test:unit' } }
        stage('Integration') { steps { sh 'npm run test:integration' } }
        stage('Lint') { steps { sh 'npm run lint' } }
    }
}

// 5. Discard old builds
options {
    buildDiscarder(logRotator(numToKeepStr: '10', daysToKeepStr: '30'))
}
```

---

## Emergency Reset

If Jenkins becomes completely unresponsive:

```bash
# 1. Stop Jenkins
docker stop jenkins
docker rm jenkins

# 2. Backup data
tar -czf jenkins-backup.tar.gz $JENKINS_HOME

# 3. Start fresh
docker-compose up -d

# 4. Restore from backup (if needed)
tar -xzf jenkins-backup.tar.gz -C $JENKINS_HOME
docker restart jenkins
```

---

## Getting Help

| Resource | URL |
|----------|-----|
| Jenkins Community | https://www.jenkins.io/community/ |
| Stack Overflow | https://stackoverflow.com/questions/tagged/jenkins |
| Gitter Chat | https://app.gitter.im/#/room/#jenkinsci_jenkins:gitter.im |
| IRC | #jenkins on Libera Chat |

---

**Next:** [Best Practices →](best-practices.md)
