#!/bin/bash
# =============================================================================
# healthcheck.sh - Jenkins Health Check Script
# =============================================================================
# This script verifies that Jenkins and all required services are healthy.
# It checks:
#   1. Docker is running
#   2. Jenkins container is running
#   3. Jenkins HTTP port is responding
#   4. Jenkins is accessible
#   5. Agents are connected
#   6. Plugin health
#
# Usage:
#   ./scripts/healthcheck.sh       # Run all checks
#   ./scripts/healthcheck.sh -v    # Verbose output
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

PASS=0
FAIL=0
WARN=0

check() {
    local name="$1"
    local status="$2"  # pass/fail/warn
    local detail="${3:-}"
    
    if [ "$status" = "pass" ]; then
        echo -e "  ${GREEN}✓${NC} $name"
        PASS=$((PASS + 1))
    elif [ "$status" = "warn" ]; then
        echo -e "  ${YELLOW}⚠${NC} $name: ${detail:-}"
        WARN=$((WARN + 1))
    else
        echo -e "  ${RED}✗${NC} $name: ${detail:-}"
        FAIL=$((FAIL + 1))
    fi
}

# =============================================================================
# Check 1: Docker is running
# =============================================================================
check_docker() {
    echo ""
    echo -e "${BLUE}━━━ Docker ━━━${NC}"
    
    if ! command -v docker &>/dev/null; then
        check "Docker installed" "fail" "Docker command not found"
        return
    fi
    check "Docker installed" "pass"

    if docker info &>/dev/null; then
        check "Docker daemon running" "pass"
        check "Docker socket accessible" "pass"
    else
        check "Docker daemon running" "fail" "Cannot connect to Docker. Is it running?"
    fi

    # Disk space
    DOCKER_DF=$(docker system df --format "table {{.Type}}\t{{.TotalCount}}\t{{.Size}}\t{{.Reclaimable}}" 2>/dev/null || echo "")
    if [ -n "$DOCKER_DF" ]; then
        LOCAL_AVAIL=$(df -BG "$PROJECT_ROOT" 2>/dev/null | awk 'NR==2{print $4}' | sed 's/G//')
        if [ "${LOCAL_AVAIL:-0}" -lt 4 ]; then
            check "Disk space" "warn" "${LOCAL_AVAIL}GB free (recommend 4GB+)"
        else
            check "Disk space" "pass" "${LOCAL_AVAIL}GB free"
        fi
    fi
}

# =============================================================================
# Check 2: Jenkins container
# =============================================================================
check_jenkins_container() {
    echo ""
    echo -e "${BLUE}━━━ Jenkins Container ━━━${NC}"

    if ! docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        check "Jenkins container running" "fail" "Container 'jenkins' not found"
        return
    fi
    check "Jenkins container running" "pass"

    # Container health status
    local health_status
    health_status=$(docker inspect jenkins --format '{{.State.Health.Status}}' 2>/dev/null || echo "unknown")
    if [ "$health_status" = "healthy" ]; then
        check "Container health" "pass" "Status: $health_status"
    elif [ "$health_status" = "starting" ]; then
        check "Container health" "warn" "Status: $health_status"
    else
        check "Container health" "warn" "Status: $health_status"
    fi

    # Uptime
    local started_at
    started_at=$(docker inspect jenkins --format '{{.State.StartedAt}}' 2>/dev/null || echo "unknown")
    if [ "$started_at" != "unknown" ]; then
        check "Container started at" "pass" "$started_at"
    fi

    # Memory usage
    local mem_usage
    mem_usage=$(docker stats jenkins --no-stream --format "{{.MemUsage}}" 2>/dev/null || echo "unknown")
    if [ "$mem_usage" != "unknown" ]; then
        check "Memory usage" "pass" "$mem_usage"
    fi
}

# =============================================================================
# Check 3: Jenkins HTTP endpoint
# =============================================================================
check_jenkins_http() {
    echo ""
    echo -e "${BLUE}━━━ Jenkins HTTP ━━━${NC}"

    local jenkins_url="http://localhost:8080"
    local http_code
    http_code=$(curl -s -o /dev/null -w "%{http_code}" --connect-timeout 5 "$jenkins_url" 2>/dev/null || echo "000")

    if [ "$http_code" = "200" ]; then
        check "HTTP responding" "pass" "Status: $http_code"
    elif [ "$http_code" = "403" ]; then
        check "HTTP responding" "pass" "Status: $http_code (CSRF protection active)"
    elif [ "$http_code" = "000" ]; then
        check "HTTP responding" "fail" "Cannot connect to $jenkins_url"
        return
    else
        check "HTTP responding" "warn" "Status: $http_code"
    fi

    # Check specific endpoints
    curl -sf --connect-timeout 5 "$jenkins_url/api/json" >/dev/null 2>&1 && \
        check "API accessible" "pass" || \
        check "API accessible" "warn" "API may require authentication"

    curl -sf --connect-timeout 5 "$jenkins_url/script" >/dev/null 2>&1 && \
        check "Script console reachable" "pass" || \
        check "Script console reachable" "warn" "May require authentication"
}

# =============================================================================
# Check 4: Plugin health
# =============================================================================
check_plugins() {
    echo ""
    echo -e "${BLUE}━━━ Plugins ━━━${NC}"

    if ! docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        check "Plugin status" "warn" "Jenkins not running"
        return
    fi

    local plugin_dir="/var/jenkins_home/plugins"
    local required_plugins=(
        "workflow-aggregator"
        "git"
        "github"
        "docker-workflow"
        "credentials-binding"
        "email-ext"
    )

    local all_installed=true
    for plugin in "${required_plugins[@]}"; do
        if docker exec jenkins test -f "${plugin_dir}/${plugin}.jpi" 2>/dev/null; then
            local version
            version=$(docker exec jenkins grep -o '"version":"[^"]*"' "${plugin_dir}/${plugin}.jpi/META-INF/MANIFEST.MF" 2>/dev/null \
                || docker exec jenkins jar tf "${plugin_dir}/${plugin}.jpi" 2>/dev/null | head -1 || echo "unknown")
            check "Plugin: $plugin" "pass" "installed"
        else
            check "Plugin: $plugin" "warn" "NOT installed (install via Manage Plugins)"
            all_installed=false
        fi
    done
}

# =============================================================================
# Check 5: Jenkins agents
# =============================================================================
check_agents() {
    echo ""
    echo -e "${BLUE}━━━ Agents ━━━${NC}"

    if ! docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        check "Agent status" "warn" "Jenkins not running"
        return
    fi

    local agent_count
    agent_count=$(docker exec jenkins java -jar /usr/share/jenkins/jenkins.war --list-runners 2>/dev/null | wc -l || echo "0")
    
    if [ "$agent_count" -gt 0 ]; then
        check "Connected agents" "pass" "$agent_count agent(s)"
    else
        check "Connected agents" "warn" "No agents connected (use 'agent any' for builds)"
    fi
}

# =============================================================================
# Check 6: Credentials store
# =============================================================================
check_credentials() {
    echo ""
    echo -e "${BLUE}━━━ Credentials ━━━${NC}"

    if ! docker ps --format '{{.Names}}' | grep -q "^jenkins$"; then
        check "Credentials store" "warn" "Jenkins not running"
        return
    fi

    if docker exec jenkins test -d /var/jenkins_home/credentials 2>/dev/null; then
        local cred_count
        cred_count=$(docker exec jenkins find /var/jenkins_home/credentials -type f 2>/dev/null | wc -l)
        check "Credentials configured" "pass" "${cred_count} credential(s)"
    else
        check "Credentials configured" "warn" "No credentials found (configure in Jenkins UI)"
    fi
}

# =============================================================================
# Summary
# =============================================================================
print_summary() {
    echo ""
    echo "╔══════════════════════════════════════════════════════════════╗"
    
    if [ "$FAIL" -eq 0 ]; then
        if [ "$WARN" -eq 0 ]; then
            echo "║  ${GREEN}✅ ALL CHECKS PASSED${NC}                                      ║"
        else
            echo "║  ${YELLOW}⚠  CHECKS PASSED WITH WARNINGS${NC}                          ║"
        fi
    else
        echo "║  ${RED}✗  SOME CHECKS FAILED${NC}                                    ║"
    fi

    echo "╠══════════════════════════════════════════════════════════════╣"
    echo "║                                                              ║"
    echo -e "║   ${GREEN}Passed:${NC}    $PASS"
    echo -e "║   ${YELLOW}Warnings:${NC}  $WARN"
    echo -e "║   ${RED}Failed:${NC}    $FAIL"
    echo "║                                                              ║"

    echo "╠══════════════════════════════════════════════════════════════╣"
    echo "║   Tips:                                                      ║"
    echo "║   • Access Jenkins: http://localhost:8080                    ║"
    echo "║   • View logs: docker logs jenkins -f                       ║"
    echo "║   • Stop Jenkins: docker-compose down                       ║"
    echo "║                                                              ║"
    echo "╚══════════════════════════════════════════════════════════════╝"
    echo ""

    if [ "$FAIL" -gt 0 ]; then
        echo -e "${YELLOW}Next steps:${NC}"
        echo "  1. Check Jenkins logs: docker logs jenkins"
        echo "  2. Ensure Docker is running: docker info"
        echo "  3. Try restarting: docker-compose restart jenkins"
        echo "  4. Full setup: ./scripts/setup.sh"
        echo ""
    fi
}

# =============================================================================
# Main
# =============================================================================
verbose=false

while getopts "v" opt; do
    case $opt in
        v) verbose=true ;;
    esac
done

echo ""
echo "╔══════════════════════════════════════════════════════════════╗"
echo "║        Jenkins Health Check                                  ║"
echo "║        khiem-dc11-jenkins                                   ║"
echo "╚══════════════════════════════════════════════════════════════╝"

check_docker
check_jenkins_container
check_jenkins_http
check_plugins
check_agents
check_credentials
print_summary
