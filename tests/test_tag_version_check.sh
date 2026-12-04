#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: 2026 The Linux Foundation

# Tests for scripts/tag-version-check.sh, the comparison the action makes
# on a tag push, and for the step of action.yaml that runs it. No pull
# request builds on a tag, so that step never runs in a test workflow:
# its condition and environment are read from action.yaml here, and its
# command is run with that environment filled in.
#
# Usage: bash tests/test_tag_version_check.sh
#
# Needs python3 with PyYAML, to read action.yaml.

set -euo pipefail

repo_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
script="$repo_root/scripts/tag-version-check.sh"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failures=0
rc=0
out=''
summary=''

fail() {
  echo "  FAIL: $*"
  failures=$((failures + 1))
}

assert_eq() {
  local expected="$1" actual="$2" what="$3"
  if [ "$expected" != "$actual" ]; then
    fail "$what: expected '$expected', got '$actual'"
  fi
}

assert_contains() {
  local needle="$1" haystack="$2" what="$3"
  case "$haystack" in
    *"$needle"*) ;;
    *) fail "$what: no '$needle' in '$haystack'" ;;
  esac
}

# Run the script for the pushed tag $1 and the declared version $2
compare() {
  local summary_file="$work/summary"
  : > "$summary_file"
  rc=0
  out=$(env GITHUB_STEP_SUMMARY="$summary_file" PUSHED_TAG="$1" \
    PROJECT_VERSION="$2" bash "$script" 2>&1) || rc=$?
  summary=$(cat "$summary_file")
}

assert_match() {
  compare "$1" "$2"
  assert_eq 0 "$rc" "rc for tag '$1' and version '$2'"
  assert_contains 'Pushed tag matches' "$out" "tag '$1' and version '$2'"
  assert_eq '' "$summary" "summary for tag '$1' and version '$2'"
}

assert_mismatch() {
  compare "$1" "$2"
  assert_eq 1 "$rc" "rc for tag '$1' and version '$2'"
  assert_contains 'does NOT match' "$out" "tag '$1' and version '$2'"
  assert_contains 'does NOT match' "$summary" \
    "summary for tag '$1' and version '$2'"
}

test_tag_as_written_matches() {
  assert_match '1.2.3' '1.2.3'
  assert_match '1.2.3rc1' '1.2.3rc1'
  assert_match 'v1.2.3' 'v1.2.3'
}

test_one_leading_v_is_forgiven() {
  assert_match 'v1.2.3' '1.2.3'
  assert_match 'v1.2.3rc1' '1.2.3rc1'
  # One, not every: the rest of the tag must be the version
  assert_match 'vv1.2.3' 'v1.2.3'
  assert_mismatch 'vv1.2.3' '1.2.3'
}

test_another_version_fails() {
  assert_mismatch 'v2.0.0' '1.2.3'
  assert_mismatch '2.0.0' '1.2.3'
  assert_mismatch 'v1.2' '1.2.3'
  assert_mismatch 'v1.2.3.0' '1.2.3'
}

test_nothing_else_is_normalised() {
  assert_mismatch 'V1.2.3' '1.2.3'
  assert_mismatch 'v1.2.3RC1' '1.2.3rc1'
  assert_mismatch '1.2.3' 'v1.2.3'
  assert_mismatch 'release-1.2.3' '1.2.3'
  assert_mismatch 'v1.2.3-rc1' '1.2.3rc1'
  assert_mismatch 'v1.2.3 ' '1.2.3'
  assert_mismatch 'v' '1.2.3'
}

test_values_compare_literally() {
  # Neither value is a pattern, an option or an escape sequence
  assert_mismatch '*' '1.2.3'
  assert_mismatch '1.2.*' '1.2.3'
  assert_mismatch '1.2.3' '1.2.*'
  assert_mismatch 'v[0-9].2.3' '1.2.3'
  assert_match '-n' '-n'
  assert_contains 'Pushed tag:      -n' "$out" "tag '-n' in the log"
  assert_match 'v1.2\n3' '1.2\n3'
  assert_contains 'Project version: 1.2\n3' "$out" "backslash in the log"
}

test_values_are_logged() {
  compare 'v2.0.0' '1.2.3'
  assert_contains 'Project version: 1.2.3' "$out" 'version in the log'
  assert_contains 'Pushed tag:      v2.0.0' "$out" 'tag in the log'
  # The summary is rendered as Markdown, so it takes neither value
  assert_eq 'Error: pushed tag does NOT match Python project version ❌' \
    "$summary" 'summary of a mismatch'
}

test_no_declared_version_fails() {
  local tag
  for tag in 'v1.2.3' '1.2.3' ''; do
    compare "$tag" ''
    assert_eq 1 "$rc" "rc for tag '$tag' and no version"
    assert_contains 'declares no version' "$out" \
      "tag '$tag' and no version"
    assert_contains 'declares no version' "$summary" \
      "summary for tag '$tag' and no version"
  done
  rc=0
  out=$(env -u PROJECT_VERSION -u GITHUB_STEP_SUMMARY PUSHED_TAG='v1.2.3' \
    bash "$script" 2>&1) || rc=$?
  assert_eq 1 "$rc" 'rc with PROJECT_VERSION unset'
  assert_contains 'declares no version' "$out" 'PROJECT_VERSION unset'
}

test_runs_without_a_summary_file() {
  rc=0
  out=$(env -u GITHUB_STEP_SUMMARY PUSHED_TAG='v1.2.3' \
    PROJECT_VERSION='1.2.3' bash "$script" 2>&1) || rc=$?
  assert_eq 0 "$rc" 'rc for a match with no summary file'
  rc=0
  out=$(env -u GITHUB_STEP_SUMMARY PUSHED_TAG='v2.0.0' \
    PROJECT_VERSION='1.2.3' bash "$script" 2>&1) || rc=$?
  assert_eq 1 "$rc" 'rc for a mismatch with no summary file'
  # The error is the last line: nothing fails after it for want of a file
  assert_eq 'Error: pushed tag does NOT match Python project version ❌' \
    "${out##*$'\n'}" 'last line of a mismatch with no summary file'
}

# Write what action.yaml says of the step that runs the script, and of
# the metadata step whose project_version it reads, one file to a field
read_action() {
  python3 - "$repo_root/action.yaml" "$work" << 'PY'
import pathlib
import sys

import yaml

steps = yaml.safe_load(pathlib.Path(sys.argv[1]).read_text())["runs"]["steps"]
out = pathlib.Path(sys.argv[2])
checks = [s for s in steps if "tag-version-check.sh" in str(s.get("run", ""))]
metadata = [s for s in steps if s.get("id") == "metadata"]
(out / "check_count").write_text(str(len(checks)))
(out / "metadata_count").write_text(str(len(metadata)))
if len(checks) == 1 and len(metadata) == 1:
    check = checks[0]
    for field in ("if", "shell", "run"):
        (out / f"check_{field}").write_text(str(check.get(field, "")))
    env = check.get("env") or {}
    (out / "check_env").write_text(
        "".join(f"{key}={value}\n" for key, value in sorted(env.items())))
    (out / "check_after_metadata").write_text(
        str(steps.index(check) > steps.index(metadata[0])))
    (out / "metadata_use_version_extract").write_text(
        repr((metadata[0].get("with") or {}).get("use_version_extract")))
PY
}

field() {
  cat "$work/$1"
}

# The fields below exist only for one step of each kind
one_step_of_each() {
  read_action
  assert_eq 1 "$(field check_count)" 'steps that run the script'
  assert_eq 1 "$(field metadata_count)" 'steps with the id metadata'
  [ "$(field check_count)" = 1 ] && [ "$(field metadata_count)" = 1 ]
}

test_action_step_is_wired_to_the_script() {
  # An expression, spelt so that the shell reads no expansion into it
  local open="\${{" close='}}'
  one_step_of_each || return 0
  # A tag push of a project that is not dynamically versioned
  assert_eq "github.ref_type == 'tag' && (inputs.python_versioning_type || steps.metadata.outputs.python_versioning_type) != 'dynamic'" \
    "$(field check_if)" 'if: of the step'
  assert_eq 'bash' "$(field check_shell)" 'shell: of the step'
  # The tag that was pushed, and the version from the caller first and
  # from the action's own metadata step second; nothing else
  assert_eq "PROJECT_VERSION=$open inputs.project_version || steps.metadata.outputs.project_version $close
PUSHED_TAG=$open github.ref_name $close" "$(field check_env)" 'env: of the step'
  assert_eq 'True' "$(field check_after_metadata)" \
    'the step follows the metadata step'
  # The declared version alone: with version detection on, a project
  # that declares none reports its latest tag, which on a tag push is
  # the tag under test
  assert_eq 'False' "$(field metadata_use_version_extract)" \
    'use_version_extract of the metadata step'
}

# Run the step's own command, as the runner would, with the environment
# its env: names
run_step() {
  rc=0
  out=$(cd "$work" && env -u GITHUB_STEP_SUMMARY \
    GITHUB_ACTION_PATH="$repo_root" PUSHED_TAG="$1" PROJECT_VERSION="$2" \
    bash --noprofile --norc -eo pipefail -c "$(field check_run)" 2>&1) ||
    rc=$?
}

test_action_step_command_runs_the_script() {
  one_step_of_each || return 0
  run_step 'v1.2.3' '1.2.3'
  assert_eq 0 "$rc" 'rc of the step for a matching tag'
  assert_contains 'Pushed tag matches' "$out" 'step for a matching tag'
  run_step 'v2.0.0' '1.2.3'
  assert_eq 1 "$rc" 'rc of the step for another version'
  assert_contains 'does NOT match' "$out" 'step for another version'
  run_step 'v1.2.3' ''
  assert_eq 1 "$rc" 'rc of the step with no declared version'
  assert_contains 'declares no version' "$out" \
    'step with no declared version'
}

run_test() {
  echo "▶ $1"
  "$1"
}

if ! python3 -c 'import yaml' 2> /dev/null; then
  echo 'ERROR: python3 cannot import yaml; install PyYAML' >&2
  exit 1
fi

run_test test_tag_as_written_matches
run_test test_one_leading_v_is_forgiven
run_test test_another_version_fails
run_test test_nothing_else_is_normalised
run_test test_values_compare_literally
run_test test_values_are_logged
run_test test_no_declared_version_fails
run_test test_runs_without_a_summary_file
run_test test_action_step_is_wired_to_the_script
run_test test_action_step_command_runs_the_script

if [ "$failures" -gt 0 ]; then
  echo "❌ $failures assertion(s) failed"
  exit 1
fi
echo "✅ All tests passed"
