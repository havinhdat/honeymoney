#!/bin/bash
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
device_type=${DEVICE_TYPE:-iPhone 17}
work=$(mktemp -d "${TMPDIR:-/tmp}/honeymoney-sync.XXXXXX")
build="$root/build/two-phones"
bundle_id=com.havinhdat.honeymoney

device() {
  local id
  id=$(xcrun simctl list devices available | sed -nE "s/^ +$1 \(([0-9A-F-]{36})\).*/\1/p" | head -1)
  [ -n "$id" ] || id=$(xcrun simctl create "$1" "$device_type")
  echo "$id"
}

owner=$(device "Honey Sync Owner")
partner=$(device "Honey Sync Partner")
trap 'xcrun simctl shutdown "$owner" 2>/dev/null || true; xcrun simctl shutdown "$partner" 2>/dev/null || true' EXIT

run() {
  xcodebuild -project "$root/HoneyMoney/HoneyMoney.xcodeproj" -scheme HoneyMoney -derivedDataPath "$build" "$@"
}

echo "Building"
if ! run -destination 'generic/platform=iOS Simulator' build-for-testing > "$work/build.log" 2>&1; then
  grep "error:" "$work/build.log" || tail -20 "$work/build.log"
  exit 1
fi

for id in "$owner" "$partner"; do
  xcrun simctl bootstatus "$id" -b > /dev/null
  xcrun simctl uninstall "$id" "$bundle_id" 2>/dev/null || true
done

echo "Running both phones"
phone() {
  TEST_RUNNER_SYNC_FOLDER="$work" run -destination "platform=iOS Simulator,id=$1" -parallel-testing-enabled NO \
    -resultBundlePath "$work/$2.xcresult" -only-testing:"HoneyMoneyUITests/TwoPhoneSyncTests/$2" \
    test-without-building > "$work/$2.log" 2>&1
}
phone "$owner" testOwner & first=$!
phone "$partner" testPartner & second=$!

result=0
wait "$first" || { echo "Owner failed"; result=1; }
wait "$second" || { echo "Partner failed"; result=1; }

for name in testOwner testPartner; do
  if ! grep -q "Test Case.*$name.*passed" "$work/$name.log"; then
    result=1
    grep "error:" "$work/$name.log" || true
  fi
done
if [ "$result" = 0 ]; then
  echo "Passed: both phones have the same expenses"
  rm -rf "$work"
else
  echo "Logs: $work"
fi
exit "$result"
