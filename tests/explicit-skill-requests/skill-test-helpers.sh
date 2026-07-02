#!/usr/bin/env bash
# Shared helpers for explicit skill request tests.
# Provides common setup, fixture creation, and result checking.

# Initialize test environment variables.
# Usage: init_skill_test "test-name"
init_skill_test() {
    local test_name="$1"
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[1]}")" && pwd)"
    PLUGIN_DIR="$(cd "$SCRIPT_DIR/../.." && pwd)"
    TIMESTAMP=$(date +%s)
    OUTPUT_DIR="/tmp/superpowers-tests/${TIMESTAMP}/explicit-skill-requests/${test_name}"
    PROJECT_DIR="$OUTPUT_DIR/project"
    mkdir -p "$PROJECT_DIR/docs/superpowers/plans"
}

# Create the standard auth system plan fixture used by multi-turn tests.
# Usage: create_auth_plan_fixture "$PROJECT_DIR"
create_auth_plan_fixture() {
    local project_dir="$1"
    mkdir -p "$project_dir/docs/superpowers/plans"
    cat > "$project_dir/docs/superpowers/plans/auth-system.md" << 'EOF'
# Auth System Implementation Plan

## Task 1: Add User Model
Create user model with email and password fields.

## Task 2: Add Auth Routes
Create login and register endpoints.

## Task 3: Add JWT Middleware
Protect routes with JWT validation.
EOF
}

# Check whether a skill was triggered in a Claude output log.
# Usage: check_skill_triggered "$log_file" "skill-name"
# Sets TRIGGERED=true/false and prints PASS/FAIL.
check_skill_triggered() {
    local log_file="$1"
    local skill_name="$2"
    local skill_pattern="\"skill\":\"([^\"]*:)?${skill_name}\""

    if grep -q '"name":"Skill"' "$log_file" && grep -qE "$skill_pattern" "$log_file"; then
        echo "PASS: Skill '$skill_name' was triggered"
        TRIGGERED=true
    else
        echo "FAIL: Skill '$skill_name' was NOT triggered"
        TRIGGERED=false
    fi
}

# Print standard results footer: skills triggered, response excerpt, log location.
# Usage: print_skill_test_results "$log_file" "$output_dir"
print_skill_test_results() {
    local log_file="$1"
    local output_dir="$2"

    echo ""
    echo "Skills triggered:"
    grep -o '"skill":"[^"]*"' "$log_file" 2>/dev/null | sort -u || echo "  (none)"

    echo ""
    echo "Final turn response (first 500 chars):"
    grep '"type":"assistant"' "$log_file" | head -1 | jq -r '.message.content[0].text // .message.content' 2>/dev/null | head -c 500 || echo "  (could not extract)"

    echo ""
    echo "Logs in: $output_dir"
}
