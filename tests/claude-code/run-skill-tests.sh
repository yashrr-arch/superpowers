#!/usr/bin/env bash
# Test runner for Claude Code skills
# Tests skills by invoking Claude Code CLI and verifying behavior
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo "========================================"
echo " Claude Code Skills Test Suite"
echo "========================================"
echo ""
echo "Repository: $(cd ../.. && pwd)"
echo "Test time: $(date)"
echo "Claude version: $(claude --version 2>/dev/null || echo 'not found')"
echo ""

# Check if Claude Code is available
if ! command -v claude &> /dev/null; then
    echo "ERROR: Claude Code CLI not found"
    echo "Install Claude Code first: https://code.claude.com"
    exit 1
fi

DEFAULT_TIMEOUT=300

source "$SCRIPT_DIR/../shared/run-tests-common.sh"

show_help() {
    echo "Usage: $0 [options]"
    echo ""
    echo "Options:"
    echo "  --verbose, -v        Show verbose output"
    echo "  --test, -t NAME      Run only the specified test"
    echo "  --timeout SECONDS    Set timeout per test (default: 300)"
    echo "  --integration, -i    Run integration tests (slow, 10-30 min)"
    echo "  --help, -h           Show this help"
    echo ""
    echo "Tests:"
    echo "  test-subagent-driven-development.sh  Test skill loading and requirements"
    echo ""
    echo "Integration Tests (use --integration):"
    echo "  test-subagent-driven-development-integration.sh  Full workflow execution"
}

parse_test_args "$@"

# List of skill tests to run (fast unit tests)
tests=(
    "test-subagent-driven-development.sh"
)

# Integration tests (slow, full execution)
integration_tests=(
    "test-subagent-driven-development-integration.sh"
    "test-requesting-code-review.sh"
)

INTEGRATION_NOTE="Note: Integration tests were not run (they take 10-30 minutes).
Use --integration flag to run full workflow execution tests."

run_test_suite "$SCRIPT_DIR"
