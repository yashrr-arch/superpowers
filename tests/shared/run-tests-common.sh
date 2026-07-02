#!/usr/bin/env bash
# Common test runner logic shared by claude-code and opencode test suites.
#
# Usage (from a suite-specific runner):
#   source "$(dirname "$0")/../shared/run-tests-common.sh"
#   SUITE_NAME="My Suite"
#   tests=("test-a.sh" "test-b.sh")
#   integration_tests=("test-slow.sh")
#   INTEGRATION_NOTE="Use --integration flag to run full workflow execution tests."
#   run_test_suite

# Parse common CLI flags into: VERBOSE, SPECIFIC_TEST, TIMEOUT, RUN_INTEGRATION.
parse_test_args() {
    VERBOSE=false
    SPECIFIC_TEST=""
    TIMEOUT="${DEFAULT_TIMEOUT:-300}"
    RUN_INTEGRATION=false

    while [[ $# -gt 0 ]]; do
        case $1 in
            --verbose|-v)
                VERBOSE=true
                shift
                ;;
            --test|-t)
                SPECIFIC_TEST="$2"
                shift 2
                ;;
            --timeout)
                TIMEOUT="$2"
                shift 2
                ;;
            --integration|-i)
                RUN_INTEGRATION=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                echo "Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
    done
}

# Run each test in the tests array; collect results; print summary.
run_test_suite() {
    local script_dir="$1"

    # Add integration tests if requested
    if [ "$RUN_INTEGRATION" = true ] && [ ${#integration_tests[@]} -gt 0 ]; then
        tests+=("${integration_tests[@]}")
    fi

    # Filter to specific test if requested
    if [ -n "$SPECIFIC_TEST" ]; then
        tests=("$SPECIFIC_TEST")
    fi

    local passed=0
    local failed=0
    local skipped=0

    for test in "${tests[@]}"; do
        echo "----------------------------------------"
        echo "Running: $test"
        echo "----------------------------------------"

        local test_path="$script_dir/$test"

        if [ ! -f "$test_path" ]; then
            echo "  [SKIP] Test file not found: $test"
            skipped=$((skipped + 1))
            continue
        fi

        if [ ! -x "$test_path" ]; then
            echo "  Making $test executable..."
            chmod +x "$test_path"
        fi

        local start_time
        start_time=$(date +%s)

        if [ "$VERBOSE" = true ]; then
            if timeout "$TIMEOUT" bash "$test_path"; then
                local end_time duration
                end_time=$(date +%s)
                duration=$((end_time - start_time))
                echo ""
                echo "  [PASS] $test (${duration}s)"
                passed=$((passed + 1))
            else
                local exit_code=$?
                local end_time duration
                end_time=$(date +%s)
                duration=$((end_time - start_time))
                echo ""
                if [ $exit_code -eq 124 ]; then
                    echo "  [FAIL] $test (timeout after ${TIMEOUT}s)"
                else
                    echo "  [FAIL] $test (${duration}s)"
                fi
                failed=$((failed + 1))
            fi
        else
            local output
            if output=$(timeout "$TIMEOUT" bash "$test_path" 2>&1); then
                local end_time duration
                end_time=$(date +%s)
                duration=$((end_time - start_time))
                echo "  [PASS] (${duration}s)"
                passed=$((passed + 1))
            else
                local exit_code=$?
                local end_time duration
                end_time=$(date +%s)
                duration=$((end_time - start_time))
                if [ $exit_code -eq 124 ]; then
                    echo "  [FAIL] (timeout after ${TIMEOUT}s)"
                else
                    echo "  [FAIL] (${duration}s)"
                fi
                echo ""
                echo "  Output:"
                echo "$output" | sed 's/^/    /'
                failed=$((failed + 1))
            fi
        fi

        echo ""
    done

    # Print summary
    echo "========================================"
    echo " Test Results Summary"
    echo "========================================"
    echo ""
    echo "  Passed:  $passed"
    echo "  Failed:  $failed"
    echo "  Skipped: $skipped"
    echo ""

    if [ "$RUN_INTEGRATION" = false ] && [ ${#integration_tests[@]} -gt 0 ]; then
        echo "Note: Integration tests were not run."
        echo "${INTEGRATION_NOTE:-Use --integration flag to include them.}"
        echo ""
    fi

    if [ $failed -gt 0 ]; then
        echo "STATUS: FAILED"
        exit 1
    else
        echo "STATUS: PASSED"
        exit 0
    fi
}
