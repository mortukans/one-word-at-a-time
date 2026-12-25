#!/bin/bash
# Builds and tests One Word at a Time on the owner's Mac mini. .github/mac-part.txt: parts joined with +
#   unit | flow | small | large | xxl | latvian
# Only simulators this script creates are touched (by ID), and they are deleted at the end.
set -uo pipefail
cd "$(dirname "$0")/../app" || exit 1
PART="+${MAC_PART:-$(awk 'NR==1{print $1}' ../.github/mac-part.txt)}+"; OUT="$RESULTS_DIR"; mkdir -p "$OUT"
has() { case "$PART" in *"+$1+"*) return 0;; *) return 1;; esac; }
stamp() { echo "== $(date -u '+%H:%M:%S') $*" | tee -a "$OUT/timeline.txt"; }
{ git rev-parse HEAD; xcodebuild -version; sw_vers; } > "$OUT/BUILD-INFO.txt"
SIMS=(); cleanup() { for s in "${SIMS[@]:-}"; do [ -n "$s" ] && { xcrun simctl shutdown "$s"; xcrun simctl delete "$s"; } >/dev/null 2>&1; done; }; trap cleanup EXIT
RT=$(xcrun simctl list runtimes -j | python3 -c "import json,sys; r=[x for x in json.load(sys.stdin)['runtimes'] if x.get('isAvailable') and x.get('platform')=='iOS']; r.sort(key=lambda x:[int(p) for p in x['version'].split('.')]); print(r[-1]['identifier'])")
newsim() { UDID=""; local n=$1; shift
  for t in "$@"; do UDID=$(xcrun simctl create "OneWord-$n-$$" "com.apple.CoreSimulator.SimDeviceType.$t" "$RT" 2>/dev/null) && { echo "$n: $t" >> "$OUT/BUILD-INFO.txt"; break; }; done
  [ -n "$UDID" ] || { echo "no simulator $n"; exit 1; }
  SIMS+=("$UDID"); xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b >/dev/null; }
RC=0
python3 ../scripts/validate_catalog.py | tee "$OUT/catalog.txt" || RC=1
xcodegen generate >/dev/null || exit 1
XC=(-project OneWordAtATime.xcodeproj -scheme OneWordAtATime -derivedDataPath "$DERIVED_DATA" -clonedSourcePackagesDirPath "$PACKAGES_DIR" CODE_SIGNING_ALLOWED=NO)
stamp build
xcodebuild build-for-testing "${XC[@]}" -destination "generic/platform=iOS Simulator" > "$OUT/build.txt" 2>&1
grep -E "error:|warning:" "$OUT/build.txt" | sort -u > "$OUT/problems.txt"
grep -qF "** TEST BUILD SUCCEEDED **" "$OUT/build.txt" || { grep "error:" "$OUT/problems.txt" | head -60; exit 1; }
t() { # name, test id
  stamp "$1"; mkdir -p "$OUT/$1"
  TEST_RUNNER_SCREENSHOT_DIR="$OUT/$1" xcodebuild test-without-building "${XC[@]}" -destination "id=$UDID" -parallel-testing-enabled NO "-only-testing:$2" > "$OUT/$1.txt" 2>&1 || RC=1
  grep -E "Test [Cc]ase.*(passed|failed|skipped)|error:|Executed" "$OUT/$1.txt" | tee "$OUT/$1-summary.txt"
  for p in "$OUT/$1"/*.png; do [ -f "$p" ] && sips -Z 1400 -s format jpeg -s formatOptions 80 "$p" --out "${p%.png}.jpg" >/dev/null 2>&1 && rm "$p"; done; }
matrix() { TEST_RUNNER_MATRIX=1 t "$1" "OneWordAtATimeUITests/DeviceMatrixUITests${2:-}"; }
SE="iPhone-SE-3rd-generation"; PRO="iPhone-17-Pro iPhone-16-Pro"; MAX="iPhone-17-Pro-Max iPhone-16-Pro-Max"
has unit && { newsim unit $PRO; t unit OneWordAtATimeTests; }
has flow && { newsim flow $PRO; t flow OneWordAtATimeUITests/FlowUITests; }
has small && { newsim small $SE; matrix small; }
has large && { newsim large $MAX; xcrun simctl ui "$UDID" appearance dark; matrix large; }
has xxl && { newsim xxl $SE; xcrun simctl ui "$UDID" content_size accessibility-extra-extra-extra-large
  # Two walks: the third is about odd words, which do not follow the text size.
  matrix xxl /testReadFinishAndQuiz; matrix xxl-screens /testLibraryEditorAndSettings; }
has latvian && { newsim latvian $SE; TEST_RUNNER_MATRIX_LANGUAGE=lv matrix latvian; }
stamp "end $RC"; exit $RC
