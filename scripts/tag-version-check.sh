#!/usr/bin/env bash
# SPDX-License-Identifier: Apache-2.0
# SPDX-FileCopyrightText: 2026 The Linux Foundation

# Check that a pushed tag names the version a project declares.
#
# Environment:
#   PUSHED_TAG           the tag whose push started the build
#   PROJECT_VERSION      the version the project's files declare; empty
#                        when they declare none
#   GITHUB_STEP_SUMMARY  step summary file; optional
#
# The tag matches the version as written, or without one leading 'v':
# v1.2.3 and 1.2.3 both match a declared 1.2.3. Nothing else is
# normalised, so 1.2.3-rc1 does not match a declared 1.2.3rc1. A project
# that declares no version fails: there is nothing to hold the tag to.
#
# Usage: bash scripts/tag-version-check.sh

set -euo pipefail

pushed_tag="${PUSHED_TAG:-}"
project_version="${PROJECT_VERSION:-}"

# The summary takes the fixed message alone; the values stay in the log
fail() {
  printf 'Error: %s ❌\n' "$1"
  if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    printf 'Error: %s ❌\n' "$1" >> "$GITHUB_STEP_SUMMARY"
  fi
  exit 1
}

if [ -z "$project_version" ]; then
  fail 'the project declares no version for the pushed tag to match'
fi

# printf, not echo: neither value may be read as an option or an escape
printf 'Project version: %s\n' "$project_version"
printf 'Pushed tag:      %s\n' "$pushed_tag"

if [ "$pushed_tag" = "$project_version" ] ||
  [ "${pushed_tag#v}" = "$project_version" ]; then
  echo 'Pushed tag matches version in Python project ✅'
else
  fail 'pushed tag does NOT match Python project version'
fi
