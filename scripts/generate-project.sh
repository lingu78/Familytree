#!/usr/bin/env bash
# Generates FamilyTree.xcodeproj from project.yml with XcodeGen.
# APP_BUNDLE_ID and APPLE_TEAM_ID can be set in the environment.
set -euo pipefail
cd "$(dirname "$0")/.."
export APP_BUNDLE_ID="${APP_BUNDLE_ID:-se.linusdolk.familytree}"
export APPLE_TEAM_ID="${APPLE_TEAM_ID:-MKSMHVZ5AM}"
command -v xcodegen >/dev/null || brew install xcodegen
xcodegen generate
