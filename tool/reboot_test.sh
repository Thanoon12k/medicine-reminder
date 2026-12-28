#!/usr/bin/env bash
set -euo pipefail
pkg=com.thahabi.dhakkirni
adb install -g build/app/outputs/flutter-apk/app-release.apk
# Exact alarms are a user-granted app-op (no USE_EXACT_ALARM); grant it like a user would
# from "Alarms & reminders", then confirm Android recorded it.
uid=$(adb shell cmd package list packages -U "$pkg" | tr -d '\r' | sed -n "s/^package:$pkg uid:\([0-9]*\).*/\1/p")
adb shell cmd appops set "$pkg" SCHEDULE_EXACT_ALARM allow
[[ -n "$uid" ]] && adb shell cmd appops set --uid "$uid" SCHEDULE_EXACT_ALARM allow
adb shell cmd appops get "$pkg" SCHEDULE_EXACT_ALARM
sleep 2
adb logcat -c
adb shell am start -W -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -n "$pkg/.MainActivity"
for _ in {1..45}; do
  due=$(adb logcat -d -s flutter:I | sed -n 's/.*DHAKKIRNI_DUE=\([0-9]*\).*/\1/p' | tail -1)
  [[ -n "$due" ]] && break
  sleep 1
done
if [[ -z "$due" ]]; then
  adb logcat -d -s flutter:I AndroidRuntime:E | tail -70
  exit 1
fi
diagnostics() {
  echo "Expected Unix time $due. Device now $(adb shell date +%s)"
  adb shell dumpsys alarm | grep -F "$pkg" | head -20 || true
  adb shell dumpsys package "$pkg" | grep -E 'stopped=|BOOT_COMPLETED|EXACT_ALARM|POST_NOTIFICATIONS' | head -12 || true
  adb logcat -d | grep -Ei 'ScheduledNotification|flutterlocalnotifications|com.thahabi.dhakkirni|AndroidRuntime: FATAL' | cut -c1-200 | tail -18 || true
}
adb shell input keyevent KEYCODE_HOME
# Allow PackageManager to persist first launch and permission grants before
# the emulator's hard reboot. A stopped package cannot receive BOOT_COMPLETED.
sleep 20
adb shell sync
diagnostics
adb shell dumpsys package "$pkg" | grep 'stopped=false notLaunched=false'
adb reboot
timeout 105 adb wait-for-device
for _ in {1..90}; do
  [[ $(adb shell getprop sys.boot_completed | tr -d '\r') == 1 ]] && break
  sleep 1
done
adb shell wm dismiss-keyguard
echo "Rebooted without reopening Dhakkirni"
sleep 6
diagnostics
adb shell dumpsys package "$pkg" | grep 'stopped=false notLaunched=false'
for type in reminder diagnostic; do
  expected=$due
  pattern='[1-9][0-9]{6,}'
  if [[ "$type" == diagnostic ]]; then
    expected=$((due+60))
    pattern=999998
  fi
  while :; do
    adb shell dumpsys notification > /tmp/dhakkirni-notifications
    now=$(adb shell date +%s | tr -d '\r')
    if grep -Eq "NotificationRecord\\(.*pkg=$pkg .*id=$pattern " /tmp/dhakkirni-notifications; then
      delay=$((now-expected))
      echo "$type notification observed at offset ${delay}s" | tee -a "$GITHUB_STEP_SUMMARY"
      (( delay >= -5 && delay <= 15 )) || exit 1
      break
    fi
    if (( now > expected+15 )); then
      diagnostics
      grep -F "$pkg" /tmp/dhakkirni-notifications | cut -c1-190 | head -12 || true
      adb logcat -d -s AndroidRuntime:E | tail -50
      exit 1
    fi
    sleep 1
  done
done
