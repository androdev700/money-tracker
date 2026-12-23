#!/usr/bin/env bash
# Runs the iPhone app's unit and UI tests on a new simulator, against a server with demo data. Leaves nothing behind.
#   scripts/test-ios.sh                                      everything
#   scripts/test-ios.sh -only-testing:MoneyTrackerUITests    options go to xcodebuild
#   scripts/test-ios.sh -resultBundlePath run.xcresult       keeps the report, with recordings of what failed
set -euo pipefail

cd "$(dirname "$0")/.."
WORK="$(mktemp -d)"
SERVER=
SIMULATOR=

step() { printf '\n\033[1m▸ %s\033[0m\n' "$*"; }

cleanup() {
  trap '' INT TERM HUP
  step "Clean up"
  if [[ -n "$SERVER" ]]; then
    kill "$SERVER" 2>/dev/null || true
    wait "$SERVER" 2>/dev/null || true
  fi
  if [[ -n "$SIMULATOR" ]]; then
    xcrun simctl shutdown "$SIMULATOR" 2>/dev/null || true
    xcrun simctl delete "$SIMULATOR" || true
    rm -rf "$HOME/Library/Logs/CoreSimulator/$SIMULATOR"
  fi
  rm -rf "$WORK"
}
trap cleanup EXIT
trap 'exit 130' INT TERM HUP

step "Demo server"
# .env isn't read, and these win over anything the shell exports. Port 0 is any free one.
export DB_PATH="$WORK/demo.db" HOST=127.0.0.1 PORT=0 TZ=Asia/Kolkata OLLAMA_URL= GMAIL_USER= GMAIL_APP_PASSWORD=
node scripts/seed-demo.ts
node server/index.ts > "$WORK/server.log" 2>&1 &
SERVER=$!
for _ in {1..50}; do
  PORT="$(sed -n 's/.*listening at http:\/\/127\.0\.0\.1:\([0-9]*\).*/\1/p' "$WORK/server.log")"
  [[ -n "$PORT" ]] && break
  sleep 0.2
done
[[ -n "$PORT" ]] || { cat "$WORK/server.log"; echo "The demo server did not start."; exit 1; }
echo "http://localhost:$PORT"

step "Simulator"
SIMULATOR="$(xcrun simctl create "Money Tracker tests" "iPhone 17 Pro")"
xcrun simctl bootstatus "$SIMULATOR" -b >/dev/null

step "Build"
XCODE=(-project ios/MoneyTracker.xcodeproj -scheme MoneyTracker -destination "id=$SIMULATOR" -derivedDataPath "$WORK/build")
xcodebuild build-for-testing -quiet "${XCODE[@]}"

step "Tests"
# xcodebuild hands TEST_RUNNER_SERVER_URL to the tests as SERVER_URL. Its -quiet would hide why a test failed.
TEST_RUNNER_SERVER_URL="http://localhost:$PORT" xcodebuild test-without-building "${XCODE[@]}" -parallel-testing-enabled NO "$@" 2>&1 |
  grep --line-buffered -E ": error:|✘|✔ Test run|^Test Case.*(passed|failed)|^\*\* TEST"
