#!/usr/bin/env bash
# Builds the benchmark against one blob_flutter version, runs it on the
# connected Android device and saves the results.
#
# Usage: ./run.sh <current|1.1.0> <run-name>
set -euo pipefail
cd "$(dirname "$0")"
# The phone to run on; defaults to the only connected device.
export ANDROID_SERIAL=${ANDROID_SERIAL:-$(adb get-serialno)}

variant=${1:?current or 1.1.0}
name=${2:?run name, e.g. current-1}
out=results/$name.jsonl
mkdir -p results

case $variant in
  current)
    rm -f pubspec_overrides.yaml
    cp variants/current.dart lib/variant.dart
    ;;
  1.1.0)
    printf 'dependency_overrides:\n  blob_flutter: 1.1.0\n' > pubspec_overrides.yaml
    cp variants/v1_1_0.dart lib/variant.dart
    ;;
  *) echo "unknown variant $variant" >&2; exit 1 ;;
esac

flutter pub get > /dev/null
flutter build apk --release --target-platform android-arm64 \
  --dart-define=QUICK=${QUICK:-false} > /dev/null
apk=build/app/outputs/flutter-apk/app-release.apk
echo "apk: $(stat -c %s "$apk") bytes"

adb install -r "$apk" > /dev/null
adb shell am force-stop dev.blobflutter.blob_benchmark
# Let the device settle between runs.
sleep "${REST_SECONDS:-60}"
adb logcat -c
adb shell am start -n dev.blobflutter.blob_benchmark/.MainActivity > /dev/null

printf '{"type":"apk","version":"%s","bytes":%s}\n' "$variant" "$(stat -c %s "$apk")" > "$out"
log=$(mktemp)
adb logcat -v raw -s flutter:I > "$log" &
logcat=$!
trap 'kill $logcat 2>/dev/null; rm -f "$log"' EXIT
for _ in $(seq 240); do
  grep -q '^BLOBBENCH .*"type":"done"' "$log" && break
  sleep 5
done
kill $logcat 2>/dev/null || true
grep '^BLOBBENCH ' "$log" | sed 's/^BLOBBENCH //' >> "$out"
grep -q '"type":"done"' "$out" || echo "warning: run did not finish" >&2
adb shell am force-stop dev.blobflutter.blob_benchmark
echo "saved $out"
