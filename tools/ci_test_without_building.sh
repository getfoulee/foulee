#!/bin/bash
# Runs a suite CI's « Apple » job already built (`build-for-testing` into
# build/dd) on one booted simulator, its result bundle in build/results where
# the report-test-failure action looks for it.
#
#   tools/ci_test_without_building.sh <scheme> <destination> <name>
#
# DERIVED_DATA names another build folder: `tools/check_build.sh --tests`
# runs the suites on what it built on this Mac (#1490). Without xcbeautify,
# as on a Mac that never installed it, only the test results are printed.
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
derived_data=${DERIVED_DATA:-build/dd}
bundle="build/results/$name.xcresult"
log="build/$name-test.log"
mkdir -p build/results

beautify() {
    if command -v xcbeautify >/dev/null; then
        xcbeautify
    else
        grep -E "✘|✔ Test run|error:|Executed [0-9]+ test|\*\* TEST" || true
    fi
}

# On a hosted runner only (`CI` is set there): the test clock of the suites
# hands over through background-priority tasks, twenty at each step, and the
# runner's virtual machine throttles that priority to a tenth of a second or
# more per task. Four are plenty at that pace, and keep a suite that steps its
# clock a hundred times within its allowance. A Mac keeps the default.
if [ -n "${CI:-}" ]; then
    export TEST_RUNNER_TASK_MEGA_YIELD_COUNT=4
fi

# On a hosted runner, xcodebuild can also hang before it opens the test session:
# 53 minutes without a line on main (#1696), until the step's timeout cut it.
# So a run that has started no test within LAUNCH_MINUTES is killed, and gets
# the second attempt like any other launch failure. Ten minutes is what a slow
# but healthy launch takes there. The raw log goes with the test results: the
# console shows nothing of a run that was cut.
started="Test run started|Test Suite .* started"
launch_marker="No test started within"
if [ -n "${CI:-}" ]; then
    LAUNCH_MINUTES=${LAUNCH_MINUTES:-15}
    log="build/results/$name-test.log"
    export NSUnbufferedIO=YES
fi

watch_launch() {
    local waited=0
    while [ "$waited" -lt $((LAUNCH_MINUTES * 60)) ]; do
        sleep "${LAUNCH_POLL:-5}"
        waited=$((waited + ${LAUNCH_POLL:-5}))
        grep -qE "$started" "$log" 2>/dev/null && return
    done
    echo "$launch_marker $LAUNCH_MINUTES min: xcodebuild is killed." >> "$log"
    pkill -9 -f "xcodebuild.*$bundle.*test-without-building"
}

for attempt in 1 2; do
    rm -rf "$bundle"
    : > "$log"
    watchdog=
    if [ -n "${LAUNCH_MINUTES:-}" ]; then
        watch_launch &
        watchdog=$!
    fi
    if xcodebuild \
        -workspace Foulee.xcworkspace \
        -scheme "$scheme" \
        -destination "$destination" \
        -configuration Debug \
        -derivedDataPath "$derived_data" \
        -resultBundlePath "$bundle" \
        -collect-test-diagnostics never \
        -test-timeouts-enabled YES \
        -default-test-execution-time-allowance 120 \
        -maximum-test-execution-time-allowance 300 \
        test-without-building 2>&1 | tee -a "$log" | beautify; then
        [ -z "$watchdog" ] || kill "$watchdog" 2>/dev/null
        exit 0
    fi
    [ -z "$watchdog" ] || kill "$watchdog" 2>/dev/null
    if [ "$attempt" = 2 ] \
        || ! grep -qE "$launch_marker|failed to launch com\.eno33\.foulee|test runner hung before establishing connection|test runner timed out while preparing to run tests|Unable to find a device matching the provided destination" "$log"; then
        exit 1
    fi
    echo "::warning::The simulator did not launch the $scheme test host; trying once more after a reboot (#1192)."
    # The destination's simulator alone, booted again before the retry: on
    # a Mac, the other simulators may be someone else's.
    udid=${destination##*id=}
    xcrun simctl shutdown "$udid" || true
    xcrun simctl bootstatus "$udid" -b || exit 1
done
