#!/bin/bash
# Run the full local check on the commit checked out and, when it passes,
# record it on GitHub as the commit status « Local check » (#1696).
#
#   tools/attest_local_check.sh
#
# The hosted macOS runner no longer gives main a verdict every time: it takes
# ten minutes to launch a test host, runs out of time, or is not there at all.
# What a Mac checks is the same list (`tools/check_build.sh --periphery
# --tests`: SwiftLint, the kit's tests, both builds, the Info.plist strings,
# the catalogs, Periphery, the iPhone, snapshot and watch tests). This script
# makes that check count: `tools/release_gate.sh` accepts a commit that
# carries the status as it accepts one whose « Apple » job passed.
#
# It refuses to attest what it did not check: tracked files must be as
# committed, and the commit must be on GitHub. The status says what ran and
# how many tests, and GitHub records who posted it. Needs `gh`, signed in
# with write access to the repository.
set -euo pipefail

cd "$(dirname "$0")/.." || exit 1
REPO="${REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}"
sha="$(git rev-parse HEAD)"

fail() {
  echo "✖ $1" >&2
  exit 1
}

git diff --quiet HEAD -- || fail "Des fichiers suivis diffèrent du commit $sha : rien n'est attesté."
gh api "repos/$REPO/commits/$sha" --jq .sha >/dev/null 2>&1 \
  || fail "Le commit $sha n'est pas sur GitHub : pousse-le d'abord."

mkdir -p build/check
log=build/check/attest.log
if ! tools/check_build.sh --periphery --tests | tee "$log"; then
  fail "Le contrôle local a échoué sur $sha : rien n'est attesté."
fi
git diff --quiet HEAD -- || fail "Des fichiers suivis ont changé pendant le contrôle : rien n'est attesté."

# « Test run with 797 tests », in the order the passes ran: snapshot and
# iPhone suites, then the watch's.
counts="$(sed -n 's/.*Test run with \([0-9]*\) tests.*/\1/p' "$log" | paste -sd+ -)"
xcode="$(xcodebuild -version | sed -n '1s/Xcode //p')"
description="check_build --periphery --tests, Xcode $xcode: ${counts:-no} tests"

gh api -X POST "repos/$REPO/statuses/$sha" \
  -f state=success \
  -f context="Local check" \
  -f description="$description" >/dev/null
echo "✔ Attesté sur $sha : $description"
