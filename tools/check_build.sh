#!/bin/bash
# Compile everything CI compiles, on this Mac, and print only what fails
# (issue #425).
#
#   tools/check_build.sh
#   tools/check_build.sh --periphery   # also the dead-code scan CI runs
#   tools/check_build.sh --tests       # also the iPhone and watch tests
#   tools/check_build.sh --periphery --tests   # what CI's « Apple » job runs
#
# Five passes, logged into build/check (gitignored), and two more on request:
#
#   1. SwiftLint, strict, when it is installed.
#   2. FouleeDomain's tests on macOS — no simulator, a few seconds.
#   3. The iPhone app, its extensions, the embedded watch app and FouleeTests
#      (`build-for-testing`, iOS Simulator).
#   4. The watch app and FouleeWatchTests (`build-for-testing`, watchOS
#      Simulator).
#   5. The Info.plist strings: reviewed in French and English, and shipped in
#      French by the bundles just built.
#   6. With --periphery, when Periphery is installed (#1078): the dead code
#      CI's « Apple » job fails on, against the same baseline. Opt-in
#      because it needs an index of its own: the one the passes above share
#      keeps records of other branches, and reports code they use as dead.
#   7. With --tests (#1490): the iPhone suites (FouleeTests,
#      FouleeSnapshotTests), then the watch suite (FouleeWatchTests), run on
#      what passes 3 and 4 built, through tools/ci_test_without_building.sh
#      as in CI, and their number of tests. Each runs on the first simulator
#      the scheme accepts, newest OS first, one already booted preferred — or
#      on IOS_SIMULATOR / WATCH_SIMULATOR when set to a simulator's id. It
#      never creates one. This is the « full local tests » fallback of
#      ADR 0038 (D10), for when CI's runners are down.
#
# Builds for this Mac's architecture only: a generic simulator destination
# would otherwise compile every architecture. Without --tests the simulator
# tests are left to CI; this is the minute-long loop before a push.
#
# The build itself goes to ~/Library/Developer/Xcode/DerivedData/FouleeCheck,
# outside the checkout: a clone under ~/Documents is protected by macOS
# privacy controls, and the test runner xcodebuild starts may not read it — the
# kit's test bundle then fails to load, reported as « executable not found ».
#
# Exits non-zero when any pass fails. Full logs: build/check/<pass>.log.

set -uo pipefail

periphery=false
tests=false
for option in "$@"; do
    case "$option" in
        --periphery) periphery=true ;;
        --tests) tests=true ;;
        *) echo "Unknown option: $option (use --periphery, --tests)"; exit 2 ;;
    esac
done

cd "$(dirname "$0")/.." || exit 1
out=build/check
dd="$HOME/Library/Developer/Xcode/DerivedData/FouleeCheck"
mkdir -p "$out"
arch=$(uname -m)
failed=()

echo "▶ Xcode: $(xcodebuild -version | head -1)"
tuist install >/dev/null && tuist generate --no-open >/dev/null || {
    echo "✖ tuist generate failed — run it by hand to see why"
    exit 1
}

# Prints the errors of one pass, without the noise around them.
report() {
    grep -E "error:|\.swift:[0-9]+:[0-9]+: warning:|\*\* (BUILD|TEST|TEST BUILD) FAILED|Test .* failed|✘" "$1" \
        | sed "s#$PWD/##" | sort -u
}

pass() {
    local name="$1"
    shift
    echo "▶ $name"
    if "$@" >"$out/$name.log" 2>&1; then
        echo "  ✔ ok"
    else
        report "$out/$name.log"
        failed+=("$name")
    fi
}

# The version mise.toml pins, the one CI's Lint job runs, when mise has it:
# an older swiftlint on PATH lacks rules and passed what CI then refused.
if command -v mise >/dev/null && mise which swiftlint >/dev/null 2>&1; then
    pass lint mise exec -- swiftlint lint --strict --quiet
elif command -v swiftlint >/dev/null; then
    pass lint swiftlint lint --strict --quiet
else
    echo "▶ lint — skipped, swiftlint not installed"
fi

pass kit xcodebuild test \
    -workspace Foulee.xcworkspace -scheme FouleeDomain \
    -destination "platform=macOS,arch=$arch" \
    -derivedDataPath "$dd"

pass ios xcodebuild build-for-testing \
    -workspace Foulee.xcworkspace -scheme Foulee \
    -destination 'generic/platform=iOS Simulator' \
    -derivedDataPath "$dd" ARCHS="$arch" ONLY_ACTIVE_ARCH=NO

pass watchos xcodebuild build-for-testing \
    -workspace Foulee.xcworkspace -scheme FouleeWatch \
    -destination 'generic/platform=watchOS Simulator' \
    -derivedDataPath "$dd" ARCHS="$arch" ONLY_ACTIVE_ARCH=NO

# Every Info.plist string reviewed in French and English, and the French the
# bundles just built ship matching their Info.plist (issue #951).
pass infoplist tools/check_infoplist_strings.py "$dd/Build/Products"

# Every string of the catalogs translated into English (#1668).
pass catalogs tools/check_string_catalogs.py

# The same index CI builds for its scan — the iPhone app, the watch app and
# the kit's tests on macOS — in a derived data folder emptied first.
dead_code() {
    local index="$dd-periphery"
    rm -rf "$index"
    local scheme destination
    for scheme in "Foulee|generic/platform=iOS Simulator" \
        "FouleeWatch|generic/platform=watchOS Simulator" \
        "FouleeDomain|platform=macOS,arch=$arch"; do
        destination="${scheme#*|}"
        xcodebuild build-for-testing -workspace Foulee.xcworkspace -scheme "${scheme%%|*}" \
            -destination "$destination" -derivedDataPath "$index" \
            ARCHS="$arch" ONLY_ACTIVE_ARCH=NO || return 1
    done
    periphery scan --skip-build \
        --index-store-path "$index/Index.noindex/DataStore" \
        --baseline .periphery.baseline.json \
        --strict --relative-results --disable-update-check
}

if $periphery; then
    if command -v periphery >/dev/null; then
        pass periphery dead_code
    else
        echo "▶ periphery — skipped, periphery not installed"
    fi
fi

# The first `device` simulator of `platform` the scheme accepts, newest OS
# first, one already booted preferred: the same reading of
# `-showdestinations` as CI's « Apple » job, so the suites run where Xcode
# says they can. Never creates one: with none, the pass fails and says so.
pick_simulator() {
    local scheme="$1" platform="$2" device="$3" candidates booted udid
    candidates=$(xcodebuild -workspace Foulee.xcworkspace -scheme "$scheme" -showdestinations 2>/dev/null \
        | awk -v platform="platform:$platform" -v device="name:$device" \
            '/Ineligible destinations/ { exit } index($0, platform) && index($0, device) && !/placeholder/' \
        | sed -n 's/.*id:\([^,]*\), OS:\([^,]*\),.*/\2 \1/p' \
        | sort -t' ' -k1,1Vr \
        | cut -d' ' -f2)
    booted=$(xcrun simctl list devices booted)
    for udid in $candidates; do
        if grep -q "$udid" <<<"$booted"; then
            echo "$udid"
            return
        fi
    done
    head -1 <<<"$candidates"
}

# One simulator suite on what the passes above built, through the script CI
# runs (its retry when the simulator fails to launch the test host included),
# then its number of tests.
suite() {
    local scheme="$1" platform="$2" device="$3" name="$4" udid="$5"
    [ -n "$udid" ] || udid=$(pick_simulator "$scheme" "$platform" "$device")
    if [ -z "$udid" ]; then
        echo "No $device on $platform that Xcode accepts for $scheme"
        return 1
    fi
    echo "Testing $scheme on simulator $udid"
    xcrun simctl bootstatus "$udid" -b >/dev/null || return 1
    DERIVED_DATA="$dd" tools/ci_test_without_building.sh "$scheme" "platform=$platform,id=$udid" "$name"
}

# The test count each suite logged, Swift Testing's and XCTest's.
count_tests() {
    grep -hoE "Test run with [0-9]+ tests?|Executed [0-9]+ tests?" "build/$1-test.log" 2>/dev/null | sort -u | sed 's/^/  /'
}

if $tests; then
    for suite in "Foulee|iOS Simulator|iPhone|ios|${IOS_SIMULATOR:-}" \
        "FouleeWatch|watchOS Simulator|Apple Watch|watchos|${WATCH_SIMULATOR:-}"; do
        IFS='|' read -r scheme platform device name udid <<<"$suite"
        if [[ " ${failed[*]:-} " == *" $name "* ]]; then
            echo "▶ $name-tests — skipped, its build failed"
            failed+=("$name-tests")
            continue
        fi
        pass "$name-tests" suite "$scheme" "$platform" "$device" "$name" "$udid"
        count_tests "$name"
    done
fi

if [ ${#failed[@]} -gt 0 ]; then
    echo "✖ failed: ${failed[*]} (logs in $out/)"
    exit 1
fi
echo "✔ all passes"
