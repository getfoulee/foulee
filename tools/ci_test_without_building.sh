#!/bin/bash
# Runs a suite CI's « Apple » job already built (`build-for-testing` into
# build/dd) on one booted simulator, its result bundle in build/results where
# the report-test-failure action looks for it.
#
#   tools/ci_test_without_building.sh <scheme> <destination> <name>
#
# The simulator often fails to launch the test host, whatever the tests
# (#1192), or, on the Xcode 27.3 image, times out preparing the runner or
# drops out of the destination list mid-run. Those failures, and only those,
# get one more attempt on the same simulator, rebooted; a red test fails at
# once.
#
# `-collect-test-diagnostics never` (issue #420): at the end of a run,
# xcodebuild asks the simulator for diagnostics, and the iOS 27 one never
# answers — every run waited out the full 600 s timeout.
#
# Test timeouts (#1488): a test that hangs fails by name after two minutes
# (five at most, for one that asks for more), instead of holding the step to
# its 30-minute limit and leaving an unfinished result bundle behind.

set -uo pipefail

cd "$(dirname "$0")/.." || exit 1
scheme=$1
destination=$2
name=$3
bundle="build/results/$name.xcresult"
log="build/$name-test.log"
mkdir -p build/results

for attempt in 1 2; do
    rm -rf "$bundle"
    if xcodebuild \
        -workspace Foulee.xcworkspace \
        -scheme "$scheme" \
        -destination "$destination" \
        -configuration Debug \
        -derivedDataPath build/dd \
        -resultBundlePath "$bundle" \
        -collect-test-diagnostics never \
        -test-timeouts-enabled YES \
        -default-test-execution-time-allowance 120 \
        -maximum-test-execution-time-allowance 300 \
        test-without-building 2>&1 | tee "$log" | xcbeautify; then
        exit 0
    fi
    if [ "$attempt" = 2 ] \
        || ! grep -qE "failed to launch com\.eno33\.foulee|test runner hung before establishing connection|test runner timed out while preparing to run tests|Unable to find a device matching the provided destination" "$log"; then
        exit 1
    fi
    echo "::warning::The simulator did not launch the $scheme test host; trying once more after a reboot (#1192)."
    xcrun simctl shutdown all || true
    # The destination's simulator, booted again before the retry.
    udid=${destination##*id=}
    xcrun simctl bootstatus "$udid" -b || exit 1
done
