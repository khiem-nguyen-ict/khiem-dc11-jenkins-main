#!/bin/bash
# =============================================================================
# cleanup.sh - Jenkins Environment Cleanup Script
# =============================================================================
# This script cleans up the Jenkins environment:
#   1. Removes Docker containers, networks, and volumes
#   2. Cleans Jenkins workspace and build artifacts
#   3. Removes dangling Docker images
#   4. Clears npm/pip caches
#
# Common mistakes:
#   - Running without understanding it will delete data
#   - Forgetting to backup JENKINS_HOME before cleanup
#
# Production considerations:
#   - In production, NEVER run cleanup without a backup
#   - Use this only for development/learning environments
#   - Backup JENKINS_HOME before any cleanup operation
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
COMPOSE_FILE="$PROJECT_ROOT/docker-compose.yml"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_info()  { echo -e "${BLUE}[INFO]${NC}  $*"; }
log_success() { echo -e "${GREEN}[OK]${NC}    $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC}  $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*"; }

confirm() {
    echo -e "${YELLOW}$1${NC}"
    read -p "Continue? [y/N] " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        log_info "Aborted."
        exit 0
    fi
}

# =============================================================================
# Full cleanup - stop containers and remove volumes
# =============================================================================
full_cleanup() {
    log_info "Stopping and removing all Docker containers..."
    docker-compose -f "$COMPOSE_FILE" down -v --remove-orphans 2>/dev/null || true
    log_success "Containers stopped and volumes removed."
}

# =============================================================================
# Clean dangling Docker resources
# =============================================================================
clean_docker() {
    log_info "Cleaning dangling Docker images..."
    docker image prune -f >/dev/null 2>&1 || true
    log_success "Dangling images removed."

    log_info "Cleaning stopped containers..."
    docker container prune -f >/dev/null 2>&1 || true
    log_success "Stopped containers removed."

    log_info "Cleaning unused networks..."
    docker network prune -f >/dev/null 2>&1 || true
    log_success "Unused networks removed."
}

# =============================================================================
# Clean Jenkins workspace
# =============================================================================
clean_jenkins_workspace() {
    log_info "Cleaning Jenkins workspace..."
    if docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        docker exec jenkins rm -rf /var/jenkins_home/workspace/* 2>/dev/null || true
        log_success "Jenkins workspace cleaned."
    else
        log_warn "Jenkins container not running. Skipping workspace cleanup."
    fi
}

# =============================================================================
# Clean build artifacts
# =============================================================================
clean_artifacts() {
    log_info "Local cleanup: removing build artifacts..."
    
    # Remove common artifact directories
    rm -rf "$PROJECT_ROOT/dist" \
           "$PROJECT_ROOT/build" \
           "$PROJECT_ROOT/.npm-cache" \
           "$PROJECT_ROOT/node_modules" \
           "$PROJECT_ROOT/.terraform" \
           "$PROJECT_ROOT/terraform.tfstate*" 2>/dev/null || true
    
    log_success "Build artifacts removed."
}

# =============================================================================
# Backup Jenkins Home
# =============================================================================
backup_jenkins_home() {
    local backup_dir="$PROJECT_ROOT/backups"
    local timestamp=$(date +%Y%m%d_%H%M%S)
    local backup_file="$backup_dir/jenkins_backup_${timestamp}.tar.gz"

    log_info "Backing up Jenkins Home to: $backup_file"

    if ! docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        log_warn "Jenkins not running. Cannot backup."
        return
    fi

    mkdir -p "$backup_dir"
    docker exec jenkins tar -czf /tmp/jenkins_backup.tar.gz /var/jenkins_home 2>/dev/null || true
    docker cp jenkins:/tmp/jenkins_backup.tar.gz "$backup_file" 2>/dev/null || true
    docker exec jenkins rm -f /tmp/jenkins_backup.tar.gz 2>/dev/null || true

    log_success "Backup saved to: $backup_file"
}

# =============================================================================
# Main
# =============================================================================
main() {
    echo ""
    log_info "Jenkins DevOps Environment Cleanup"
    echo ""

    if docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        confirm "Stop Jenkins and remove all containers and volumes?"
        full_cleanup
    else
        log_info "Jenkins container is not running."
    fi

    clean_docker
    clean_jenkins_workspace
    clean_artifacts

    # Optional backup
    read -p "Backup Jenkins Home before cleanup? [y/N] " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        backup_jenkins_home
    fi

    echo ""
    log_success "Cleanup complete!"
    log_info "To restart: ./scripts/setup.sh"
}

main "$@"
