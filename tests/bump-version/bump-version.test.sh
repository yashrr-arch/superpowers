#!/usr/bin/env bash
#
# Unit tests for scripts/bump-version.sh
#
# Creates isolated fixture repos with .version-bump.json and
# versioned JSON files, then exercises --check, --audit, and bump.
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
BUMP_SCRIPT_SOURCE="$REPO_ROOT/scripts/bump-version.sh"

FAILURES=0
TEST_ROOT=""

pass() { echo "  [PASS] $1"; }

fail() {
  echo "  [FAIL] $1"
  FAILURES=$((FAILURES + 1))
}

assert_equals() {
  local actual="$1" expected="$2" description="$3"
  if [[ "$actual" == "$expected" ]]; then
    pass "$description"
  else
    fail "$description"
    echo "    expected: $expected"
    echo "    actual:   $actual"
  fi
}

assert_contains() {
  local haystack="$1" needle="$2" description="$3"
  if printf '%s' "$haystack" | grep -Fq -- "$needle"; then
    pass "$description"
  else
    fail "$description"
    echo "    expected to find: $needle"
  fi
}

assert_not_contains() {
  local haystack="$1" needle="$2" description="$3"
  if printf '%s' "$haystack" | grep -Fq -- "$needle"; then
    fail "$description"
    echo "    did not expect to find: $needle"
  else
    pass "$description"
  fi
}

cleanup() {
  if [[ -n "$TEST_ROOT" && -d "$TEST_ROOT" ]]; then
    rm -rf "$TEST_ROOT"
  fi
}

# Install bump-version.sh into fixture so REPO_ROOT resolves to fixture root
install_bump_script() {
  local dir="$1"
  mkdir -p "$dir/scripts"
  cp "$BUMP_SCRIPT_SOURCE" "$dir/scripts/bump-version.sh"
  chmod +x "$dir/scripts/bump-version.sh"
}

write_fixture() {
  local dir="$1"

  mkdir -p "$dir/.claude-plugin"

  cat > "$dir/package.json" <<'EOF'
{
  "name": "test-fixture",
  "version": "1.0.0"
}
EOF

  cat > "$dir/.claude-plugin/plugin.json" <<'EOF'
{
  "name": "superpowers",
  "version": "1.0.0"
}
EOF

  cat > "$dir/.version-bump.json" <<'EOF'
{
  "files": [
    { "path": "package.json", "field": "version" },
    { "path": ".claude-plugin/plugin.json", "field": "version" }
  ],
  "audit": {
    "exclude": [
      ".version-bump.json",
      "scripts",
      ".git"
    ]
  }
}
EOF

  install_bump_script "$dir"

  git init -q "$dir"
  git -C "$dir" config user.name "Test"
  git -C "$dir" config user.email "test@test.com"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "fixture"
}

write_drifted_fixture() {
  local dir="$1"

  mkdir -p "$dir/.claude-plugin"

  cat > "$dir/package.json" <<'EOF'
{
  "name": "test-fixture",
  "version": "1.0.0"
}
EOF

  cat > "$dir/.claude-plugin/plugin.json" <<'EOF'
{
  "name": "superpowers",
  "version": "2.0.0"
}
EOF

  cat > "$dir/.version-bump.json" <<'EOF'
{
  "files": [
    { "path": "package.json", "field": "version" },
    { "path": ".claude-plugin/plugin.json", "field": "version" }
  ],
  "audit": {
    "exclude": [
      ".version-bump.json",
      "scripts",
      ".git"
    ]
  }
}
EOF

  install_bump_script "$dir"

  git init -q "$dir"
  git -C "$dir" config user.name "Test"
  git -C "$dir" config user.email "test@test.com"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m "fixture"
}

main() {
  echo "=== Test: bump-version.sh ==="

  TEST_ROOT="$(mktemp -d)"
  trap cleanup EXIT

  local fixture="$TEST_ROOT/synced"
  local drifted="$TEST_ROOT/drifted"

  write_fixture "$fixture"
  write_drifted_fixture "$drifted"

  local bump="$fixture/scripts/bump-version.sh"
  local drifted_bump="$drifted/scripts/bump-version.sh"

  # --- --help ---
  echo ""
  echo "Help assertions..."
  local help_output help_status
  help_output="$("$bump" --help 2>&1)" || true
  help_status=$?
  assert_equals "$help_status" "0" "--help exits 0"
  assert_contains "$help_output" "Usage:" "--help shows usage"
  assert_contains "$help_output" "--check" "--help mentions --check"
  assert_contains "$help_output" "--audit" "--help mentions --audit"

  # --- --check (synced) ---
  echo ""
  echo "Check (synced) assertions..."
  local check_output check_status
  set +e
  check_output="$("$bump" --check 2>&1)"
  check_status=$?
  set -e
  assert_equals "$check_status" "0" "--check exits 0 when synced"
  assert_contains "$check_output" "1.0.0" "--check shows version"
  assert_contains "$check_output" "All declared files are in sync" "--check confirms sync"

  # --- --check (drifted) ---
  echo ""
  echo "Check (drifted) assertions..."
  local drift_output drift_status
  set +e
  drift_output="$("$drifted_bump" --check 2>&1)"
  drift_status=$?
  set -e
  assert_equals "$drift_status" "1" "--check exits 1 when drifted"
  assert_contains "$drift_output" "DRIFT DETECTED" "--check detects drift"

  # --- bump ---
  echo ""
  echo "Bump assertions..."
  local bump_output bump_status
  set +e
  bump_output="$("$bump" 3.0.0 2>&1)"
  bump_status=$?
  set -e
  assert_equals "$bump_status" "0" "bump exits 0"
  assert_contains "$bump_output" "3.0.0" "bump output mentions new version"

  # Verify files were actually updated
  local pkg_version plugin_version
  pkg_version="$(jq -r '.version' "$fixture/package.json")"
  plugin_version="$(jq -r '.version' "$fixture/.claude-plugin/plugin.json")"
  assert_equals "$pkg_version" "3.0.0" "package.json bumped to 3.0.0"
  assert_equals "$plugin_version" "3.0.0" "plugin.json bumped to 3.0.0"

  # --- --check after bump (should be synced) ---
  echo ""
  echo "Check (after bump) assertions..."
  set +e
  check_output="$("$bump" --check 2>&1)"
  check_status=$?
  set -e
  assert_equals "$check_status" "0" "--check exits 0 after bump"
  assert_contains "$check_output" "3.0.0" "--check shows new version after bump"

  # --- invalid version format ---
  echo ""
  echo "Invalid version assertions..."
  local bad_version_output bad_version_status
  set +e
  bad_version_output="$("$bump" "not-a-version" 2>&1)"
  bad_version_status=$?
  set -e
  assert_equals "$bad_version_status" "1" "invalid version exits 1"
  assert_contains "$bad_version_output" "doesn't look like a version" "invalid version shows error"

  # --- unknown flag ---
  echo ""
  echo "Unknown flag assertions..."
  set +e
  bad_version_output="$("$bump" --bogus 2>&1)"
  bad_version_status=$?
  set -e
  assert_equals "$bad_version_status" "1" "unknown flag exits 1"
  assert_contains "$bad_version_output" "unknown flag" "unknown flag shows error"

  # --- --audit ---
  echo ""
  echo "Audit assertions..."
  # Add an undeclared file containing the version string
  echo "Version is 3.0.0 here" > "$fixture/README.md"
  git -C "$fixture" add README.md
  git -C "$fixture" commit -q -m "add readme"
  local audit_output
  set +e
  audit_output="$("$bump" --audit 2>&1)"
  set -e
  assert_contains "$audit_output" "UNDECLARED" "--audit detects undeclared version references"
  assert_contains "$audit_output" "README.md" "--audit names the undeclared file"

  # --- missing file handling ---
  echo ""
  echo "Missing file assertions..."
  local missing_dir="$TEST_ROOT/missing"
  mkdir -p "$missing_dir/.claude-plugin"
  cat > "$missing_dir/.version-bump.json" <<'EOF'
{
  "files": [
    { "path": "package.json", "field": "version" },
    { "path": "nonexistent.json", "field": "version" }
  ],
  "audit": { "exclude": [".version-bump.json", "scripts", ".git"] }
}
EOF
  cat > "$missing_dir/package.json" <<'EOF'
{ "version": "1.0.0" }
EOF
  install_bump_script "$missing_dir"
  git init -q "$missing_dir"
  git -C "$missing_dir" config user.name "Test"
  git -C "$missing_dir" config user.email "test@test.com"
  git -C "$missing_dir" add -A
  git -C "$missing_dir" commit -q -m "fixture"

  local missing_bump="$missing_dir/scripts/bump-version.sh"
  local missing_file_output
  set +e
  missing_file_output="$("$missing_bump" --check 2>&1)"
  set -e
  assert_contains "$missing_file_output" "MISSING" "--check reports missing files"

  set +e
  missing_file_output="$("$missing_bump" 2.0.0 2>&1)"
  set -e
  assert_contains "$missing_file_output" "SKIP (missing)" "bump skips missing files"
  local existing_version
  existing_version="$(jq -r '.version' "$missing_dir/package.json")"
  assert_equals "$existing_version" "2.0.0" "existing file still gets bumped"

  # --- nested field path (e.g., plugins.0.version) ---
  echo ""
  echo "Nested field assertions..."
  local nested_dir="$TEST_ROOT/nested"
  mkdir -p "$nested_dir"
  cat > "$nested_dir/manifest.json" <<'EOF'
{
  "plugins": [
    {
      "name": "test",
      "version": "1.0.0"
    }
  ]
}
EOF
  cat > "$nested_dir/.version-bump.json" <<'EOF'
{
  "files": [
    { "path": "manifest.json", "field": "plugins.0.version" }
  ],
  "audit": { "exclude": [".version-bump.json", "scripts", ".git"] }
}
EOF
  install_bump_script "$nested_dir"
  git init -q "$nested_dir"
  git -C "$nested_dir" config user.name "Test"
  git -C "$nested_dir" config user.email "test@test.com"
  git -C "$nested_dir" add -A
  git -C "$nested_dir" commit -q -m "fixture"

  local nested_bump="$nested_dir/scripts/bump-version.sh"
  set +e
  local nested_check_output
  nested_check_output="$("$nested_bump" --check 2>&1)"
  set -e
  assert_contains "$nested_check_output" "1.0.0" "--check reads nested field path"

  set +e
  "$nested_bump" 4.0.0 >/dev/null 2>&1
  set -e
  local nested_version
  nested_version="$(jq -r '.plugins[0].version' "$nested_dir/manifest.json")"
  assert_equals "$nested_version" "4.0.0" "bump updates nested field path"

  # ========== Summary ==========
  echo ""
  if [[ $FAILURES -ne 0 ]]; then
    echo "=== $FAILURES FAILURE(S) ==="
    exit 1
  else
    echo "=== All tests passed ==="
  fi
}

main
