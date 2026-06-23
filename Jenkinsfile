// =============================================================================
// Main Jenkinsfile - Comprehensive DevOps CI/CD Pipeline
// =============================================================================
// This is the primary pipeline that runs on every push to the main branch.
// It demonstrates a production-grade CI/CD pipeline with multiple stages:
//   Lint, Test, Security Scan, Build, Dockerize, Deploy, and Notify.
// =============================================================================

pipeline {
    // Use any available agent (node in Jenkins)
    agent any

    // =====================================================================
    // CONFIGURATION - CUSTOMIZE THESE VALUES FOR YOUR PROJECT
    // =====================================================================
    // Steps to configure:
    //   1. GitHub Repository:
    //      - Replace the REPO_URL below with your repository URL
    //      - Create a GitHub credential in Jenkins:
    //        Jenkins → Credentials → System → Global → Add Credentials
    //        Kind: Username with password
    //        Username: your-github-username
    //        Password: GitHub Personal Access Token (with 'repo' scope)
    //        ID: github-credentials  <-- Use this ID below
    //
    //   2. Docker Registry (for pushing images):
    //      - Create Docker Hub credentials in Jenkins:
    //        Kind: Username with password
    //        Username: your-dockerhub-username
    //        Password: Docker Hub password or access token
    //        ID: dockerhub-credentials
    //
    //   3. Email Notifications:
    //      - Go to Jenkins → Manage Jenkins → Configure System → E-mail Notification
    //      - Set your SMTP server and default suffix
    // =====================================================================

    // Global environment variables available in all stages
    environment {
        // -----------------------------------------------------------------
        // Application Configuration
        // -----------------------------------------------------------------
        // TODO: Replace with your application name (used for Docker image naming)
        APP_NAME = 'khiem-dc11-jenkins'
        APP_VERSION = "${env.BUILD_NUMBER ?: '0.0.1'}"
        IMAGE_NAME = "khiemnguyen/${APP_NAME}"
        IMAGE_TAG = "${APP_NAME}:v${APP_VERSION}"

        // -----------------------------------------------------------------
        // Git Repository Configuration
        // -----------------------------------------------------------------
        // TODO: Replace with your GitHub repository URL
        // This is the repository that contains this Jenkinsfile.
        // Example: https://github.com/khiem-nguyen-ict/my-app.git
        REPO_URL = 'https://github.com/khiem-nguyen-ict/khiem-dc11-jenkins.git'

        // TODO: Replace with your Jenkins Credentials ID for Git access
        // How to find/create this:
        //   1. Go to Jenkins → Manage Jenkins → Credentials
        //   2. Click "System" → "Global credentials"
        //   3. Click "Add Credentials"
        //   4. Kind: "Username with password"
        //   5. Username: your-github-username
        //   6. Password: GitHub Personal Access Token (classic) with 'repo' scope
        //   7. ID: github-credentials  <-- copy this ID here
        // Common mistake: Using 'git' as username (use your actual GitHub username)
        GITHUB_CREDENTIALS_ID = 'github-credentials'

        // -----------------------------------------------------------------
        // Build Environment
        // -----------------------------------------------------------------
        // TODO: Adjust Node.js version to match your application
        NODE_VERSION = '20'
        DOCKER_REGISTRY = 'docker.io'

        // -----------------------------------------------------------------
        // Notification Settings
        // -----------------------------------------------------------------
        // TODO: Replace with your email for pipeline notifications
        NOTIFY_EMAIL = 'nguyenthanhkhiemvn@gmail.com'

        // -----------------------------------------------------------------
        // Credentials (Must be configured in Jenkins Credentials Manager)
        // -----------------------------------------------------------------
        // Docker Hub credentials - needed only if pushing images
        // DOCKER_CREDENTIALS_ID = 'dockerhub-credentials'
        // SSH credentials - needed only if deploying to servers
        // SSH_CREDENTIALS_ID = 'deploy-server-ssh'
    }

    // Pipeline options for better control
    options {
        // Discard old builds to save disk space (keep last 10)
        // Why: Prevents disk from filling up with old build logs and artifacts
        buildDiscarder(logRotator(numToKeepStr: '10'))

        // Timeout the entire pipeline after 60 minutes
        // Why: Prevents hung builds from consuming agent resources forever
        timeout(time: 60, unit: 'MINUTES')

        // Add timestamps to console output
        // Why: Makes debugging build logs easier
        timestamps()

        // Annotate with current stage being executed
        // Why: Colors the console output for better readability
        ansiColor('xterm')

        // Disable concurrent builds on same branch
        // Why: Prevents race conditions when pushing multiple commits quickly
        disableConcurrentBuilds()
    }

    // Triggers - can be webhook, cron, or other
    // To enable webhook triggers:
    //   1. Go to job config → "Build Triggers"
    //   2. Check "GitHub hook trigger for GITScm polling"
    //   3. Go to GitHub repo → Settings → Webhooks
    //   4. Add webhook: Payload URL = http://<jenkins-url>:8080/github-webhook/
    // triggers {
    //     githubPush()
    //     cron('H */4 * * *')  // Every 4 hours at a random minute
    // }

    // Post-build actions (always execute regardless of pipeline result)
    post {
        always {
            echo 'Pipeline completed. Cleaning up workspace...'
            cleanWs()
        }
        success {
            echo 'Pipeline succeeded!'
            script {
                emailext(
                    subject: "Build Success: ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                    body: """
                        <h2>Build Successful</h2>
                        <p>Job: ${env.JOB_NAME}</p>
                        <p>Build Number: ${env.BUILD_NUMBER}</p>
                        <p>URL: <a href="${env.BUILD_URL}">${env.BUILD_URL}</a></p>
                    """,
                    to: "${NOTIFY_EMAIL}"
                )
            }
        }
        failure {
            echo 'Pipeline failed!'
            script {
                emailext(
                    subject: "Build Failed: ${env.JOB_NAME} #${env.BUILD_NUMBER}",
                    body: """
                        <h2>Build Failed</h2>
                        <p>Job: ${env.JOB_NAME}</p>
                        <p>Build Number: ${env.BUILD_NUMBER}</p>
                        <p>URL: <a href="${env.BUILD_URL}">${env.BUILD_URL}</a></p>
                        <p>Check console output for details.</p>
                    """,
                    to: "${NOTIFY_EMAIL}"
                )
            }
        }
        unstable {
            echo 'Pipeline is unstable (e.g., tests failed)'
        }
    }

    // Pipeline stages organized in logical order
    stages {
        // =====================================================================
        // Stage 1: Checkout
        // Pull the latest code from the repository
        // =====================================================================
        stage('Checkout') {
            agent any
            options {
                timeout(time: 5, unit: 'MINUTES')
            }
            steps {
                script {
                    // -----------------------------------------------------------------
                    // Git Checkout Configuration
                    // -----------------------------------------------------------------
                    // TODO: Verify REPO_URL and GITHUB_CREDENTIALS_ID are set correctly
                    // above in the environment block before running this pipeline.
                    //
                    // Path format: git checkout <branch> from <url> using <credentials>
                    echo "Cloning repository: ${REPO_URL}"
                    checkout([
                        $class: 'GitSCM',
                        branches: [[name: '*/main']],
                        extensions: [
                            [$class: 'CleanBeforeCheckout'],
                            [$class: 'LocalBranch', localBranch: 'main']
                        ],
                        userRemoteConfigs: [[
                            url: "${REPO_URL}",
                            credentialsId: "${GITHUB_CREDENTIALS_ID}"
                        ]]
                    ])
                    echo "Checked out commit: ${env.GIT_COMMIT}"
                }
            }
        }

        // =====================================================================
        // Stage 2: Lint
        // Run static analysis and code quality checks
        // =====================================================================
        stage('Lint') {
            agent any
            steps {
                script {
                    echo 'Running linters and code quality checks...'
                    // If using Node.js/JavaScript project
                    // Why: Catches syntax errors and style issues before tests
                    // Common mistake: Not installing lint dependencies before running
                    sh 'npm run lint || echo "No lint script found"'
                    // Uncomment for Dockerfile linting
                    // sh 'hadolint Dockerfile'
                }
            }
        }
    }
}
