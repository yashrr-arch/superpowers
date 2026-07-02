#!/usr/bin/env bash
# Main test runner for OpenCode plugin test suite
# Runs all tests and reports results
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$SCRIPT_DIR"

echo "========================================"
echo " OpenCode Plugin Test Suite"
echo "========================================"
echo ""
echo "Repository: $(cd ../.. && pwd)"
echo "Test time: $(date)"
echo ""

DEFAULT_TIMEOUT=300

source "$SCRIPT_DIR/../shared/run-tests-common.sh"

show_help() {
    echo "Usage: $0 [options]"
    echo ""
    echo "Options:"
    echo "  --integration, -i  Run integration tests (requires OpenCode)"
    echo "  --verbose, -v      Show verbose output"
    echo "  --test, -t NAME    Run only the specified test"
    echo "  --timeout SECONDS  Set timeout per test (default: 300)"
    echo "  --help, -h         Show this help"
    echo ""
    echo "Tests:"
    echo "  test-plugin-loading.sh  Verify plugin installation and structure"
    echo "  test-bootstrap-caching.sh  Verify bootstrap content caching"
    echo "  test-tools.sh           Test use_skill and find_skills tools (integration)"
    echo "  test-priority.sh        Test skill priority resolution (integration)"
}

parse_test_args "$@"

# List of tests to run (no external dependencies)
tests=(
    "test-plugin-loading.sh"
    "test-bootstrap-caching.sh"
)

# Integration tests (require OpenCode)
integration_tests=(
    "test-tools.sh"
    "test-priority.sh"
)

INTEGRATION_NOTE="Use --integration flag to run tests that require OpenCode."

run_test_suite "$SCRIPT_DIR"
