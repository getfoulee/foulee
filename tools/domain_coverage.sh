#!/usr/bin/env bash
# FouleeDomain's line coverage (issue #718), read from the result bundle of
# its tests run with `-enableCodeCoverage YES`. Prints the figure, writes the
# report beside the bundle (`<bundle>.coverage.json`), and fails under the
# floor.
#
# The floor sits a couple of points under the coverage measured when it was
# set, so a change that adds logic without tests turns CI's « Apple » check red. Raise
# it when the coverage rises for good; never lower it to make a change pass.
#
# Usage: tools/domain_coverage.sh <path/to/kit.xcresult>
set -euo pipefail

# Measured at 89.5 % on 2026-12-16 (Xcode 27.2, 911 tests, 7,149 lines).
floor=87.5

bundle=${1:?usage: tools/domain_coverage.sh <xcresult>}
report="${bundle%.xcresult}.coverage.json"
xcrun xccov view --report --json "$bundle" > "$report"

coverage=$(jq -r '[.targets[] | select(.name == "FouleeDomain.framework")][0].lineCoverage // empty' "$report")
if [ -z "$coverage" ]; then
    echo "error: no FouleeDomain target in $report" >&2
    exit 1
fi
percent=$(awk -v c="$coverage" 'BEGIN { printf "%.1f", c * 100 }')

summary="FouleeDomain line coverage: **${percent} %** (floor ${floor} %)"
echo "$summary"
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    echo "$summary" >> "$GITHUB_STEP_SUMMARY"
fi

if awk -v p="$percent" -v f="$floor" 'BEGIN { exit !(p < f) }'; then
    echo "error: FouleeDomain line coverage ${percent} % is under the floor of ${floor} %" >&2
    exit 1
fi
