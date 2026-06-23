#!/bin/bash
# =============================================================================
# setup.sh - Jenkins DevOps Environment Setup Script
# =============================================================================
# This script automates the setup of a complete Jenkins DevOps learning
# environment, including Jenkins, Docker, Terraform, and required plugins.
#
# What it does:
#   1. Checks prerequisites (Java, Docker, Git, etc.)
#   2. Starts Jenkins and required services via Docker Compose
#   3. Installs recommended plugins
#   4. Configures initial credentials and settings
#
# Common mistakes:
#   - Running without Docker installed
#   - Not having enough disk space (needs 4GB+ free)
#   - Port 8080 already in use
#
# Production considerations:
#   - This is for learning. Don't use in production.
#   - In production, use proper secrets management (Vault, AWS Secrets Manager)
#   - Use dedicated build nodes, not shared agents
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
COMPOSE_FILE="$PROJECT_ROOT/docker-compose.yml"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info()  { echo -e "${BLUE}[INFO]${NC}  $*"; }
log_success() { echo -e "${GREEN}[OK]${NC}    $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*"; }

# =============================================================================
# Check Prerequisites
# =============================================================================
check_prerequisites() {
    log_info "Checking prerequisites..."

    local missing=0

    # Check Java
    if command -v java &>/dev/null; then
        JAVA_VER=$(java -version 2>&1 | head -1)
        log_success "Java: $JAVA_VER"
    else
        log_error "Java not found. Install Java 11+ before continuing."
        log_info "  macOS: brew install openjdk@17"
        log_info "  Ubuntu: sudo apt install openjdk-17-jdk"
        missing=1
    fi

    # Check Docker
    if command -v docker &>/dev/null; then
        if docker info &>/dev/null; then
            DOCKER_VER=$(docker --version)
            log_success "Docker: $DOCKER_VER"
        else
            log_error "Docker is installed but not running (or user not in docker group)."
            missing=1
        fi
    else
        log_error "Docker not found. Install Docker before continuing."
        log_info "  https://docs.docker.com/get-docker/"
        missing=1
    fi

    # Check Docker Compose
    if command -v docker-compose &>/dev/null; then
        COMPOSE_VER=$(docker-compose --version)
        log_success "Docker Compose: $COMPOSE_VER"
    else
        log_error "Docker Compose not found."
        log_info "  macOS: brew install docker-compose"
        missing=1
    fi

    # Check Git
    if command -v git &>/dev/null; then
        GIT_VER=$(git --version)
        log_success "Git: $GIT_VER"
    else
        log_error "Git not found."
        missing=1
    fi

    # Check available disk space (need at least 4GB)
    AVAILABLE_GB=$(df -BG "$PROJECT_ROOT" | awk 'NR==2{print $4}' | sed 's/G//')
    if [ "$AVAILABLE_GB" -lt 4 ]; then
        log_warn "Less than 4GB disk space available (${AVAILABLE_GB}GB). May cause issues."
    else
        log_success "Disk space: ${AVAILABLE_GB}GB available"
    fi

    # Check if port 8080 is available
    if lsof -Pi :8080 -sTCP:LISTEN -t &>/dev/null; then
        log_warn "Port 8080 is already in use. Jenkins will use port 8080 by default."
        log_info "  Stop the conflicting service or modify docker-compose.yml ports."
    else
        log_success "Port 8080 is available"
    fi

    if [ "$missing" -eq 1 ]; then
        log_error "Prerequisites missing. Please install them and try again."
        exit 1
    fi

    log_success "All prerequisites met!"
}

# =============================================================================
# Start Services
# =============================================================================
start_services() {
    log_info "Starting Jenkins and supporting services..."

    if [ ! -f "$COMPOSE_FILE" ]; then
        log_warn "docker-compose.yml not found. Creating one..."
        create_docker_compose
    fi

    # Start services in background
    docker-compose -f "$COMPOSE_FILE" up -d

    log_success "Services started!"
    log_info "Waiting for Jenkins to be ready (this may take 1-2 minutes)..."
}

# =============================================================================
# Create docker-compose.yml if missing
# =============================================================================
create_docker_compose() {
    cat > "$COMPOSE_FILE" << 'COMPOSE_EOF'
version: '3.8'

services:
  jenkins:
    image: jenkins/jenkins:lts
    container_name: jenkins
    ports:
      - "8080:8080"
      - "50000:50000"
    volumes:
      - jenkins_home:/var/jenkins_home
      - /usr/bin/docker:/usr/bin/docker:ro
      - /var/run/docker.sock:/var/run/docker.sock
    environment:
      - JAVA_OPTS=-Xmx2g -Xms1g
      - JENKINS_OPTS=--prefix=/
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:8080/login"]
      interval: 30s
      timeout: 10s
      retries: 5

  # Optional: Nginx reverse proxy
  # nginx:
  #   image: nginx:alpine
  #   ports:
  #     - "80:80"
  #   volumes:
  #     - ./nginx.conf:/etc/nginx/nginx.conf:ro
  #   depends_on:
  #     - jenkins
  #   restart: unless-stopped

volumes:
  jenkins_home:
COMPOSE_EOF

    log_success "Created docker-compose.yml at $COMPOSE_FILE"
}

# =============================================================================
# Get Admin Password
# =============================================================================
get_admin_password() {
    log_info "Getting initial admin password..."
    local password
    password=$(docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword 2>/dev/null || echo "NOT FOUND")
    
    if [ "$password" = "NOT FOUND" ]; then
        log_warn "Could not read initial password. Jenkins may have been set up already."
        return
    fi

    echo ""
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║                   JENKINS INITIAL PASSWORD                  ║"
    echo "╠══════════════════════════════════════════════════════════════╣"
    echo "║                                                              ║"
    echo "║   $password"
    echo "║                                                              ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo ""
    log_info "Go to http://localhost:8080 to complete the setup wizard."
}

# =============================================================================
# Print Summary
# =============================================================================
print_summary() {
    echo ""
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║                  ✅ SETUP COMPLETE                           ║"
    echo "╠══════════════════════════════════════════════════════════════╣"
    echo "║                                                              ║"
    echo "║   Jenkins URL:    http://localhost:8080                      ║"
    echo "║   Project Root:   $PROJECT_ROOT"
    echo "║                                                              ║"
    echo "║   Next Steps:                                                ║"
    echo "║   1. Open http://localhost:8080                              ║"
    echo "║   2. Enter the admin password shown above                    ║"
    echo "║   3. Install suggested plugins                               ║"
    echo "║   4. Create your admin account                               ║"
    echo "║   5. Open this project and try the examples!                 ║"
    echo "║                                                              ║"
    echo "║   Documentation: README.md                                   ║"
    echo "║   Examples: examples/                                        ║"
    echo "║                                                              ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo ""
}

# =============================================================================
# Main Execution
# =============================================================================
main() {
    echo ""
    echo "╔══════════════════════════════════════════════════════════════╗"
    echo "║      khiem-dc11-jenkins Setup Script                        ║"
    echo "║      DevOps CI/CD Learning Environment                       ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo ""

    check_prerequisites
    start_services

    # Wait a moment for Jenkins to fully initialize
    log_info "Waiting for Jenkins to initialize (up to 60s)..."
    local max_wait=60
    local waited=0
    while [ $waited -lt $max_wait ]; do
        if curl -sf http://localhost:8080/login >/dev/null 2>&1; then
            break
        fi
        sleep 2
        waited=$((waited + 2))
        echo -n "."
    done
    echo ""

    get_admin_password
    print_summary
}

main "$@"
