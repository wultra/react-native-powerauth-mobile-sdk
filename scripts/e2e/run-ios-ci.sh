#!/usr/bin/env bash
#
# Copyright 2026 Wultra s.r.o.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#

set -euo pipefail

corepack enable
corepack prepare yarn@4.3.1 --activate

mkdir -p artifacts/e2e

require_env_key() {
  key="$1"
  if ! grep -E "^${key}=.+$" testapp/.env >/dev/null 2>&1; then
    echo "[e2e] Missing or empty ${key} in testapp/.env"
    exit 1
  fi
}

if [ ! -s testapp/.env ]; then
  echo "[e2e] Missing testapp/.env"
  exit 1
fi

require_env_key "POWERAUTH_CLOUD_URL"
require_env_key "POWERAUTH_CLOUD_USERNAME"
require_env_key "POWERAUTH_CLOUD_PASSWORD"
require_env_key "POWERAUTH_CLOUD_APP_ID"
require_env_key "ENROLLMENT_SERVER_URL"
require_env_key "TEST_COLLECTOR_URL"

MODE="${E2E_MODE:-full}"
case "${MODE}" in
  rn|cordova|full)
    ;;
  *)
    echo "[e2e] Invalid E2E_MODE '${MODE}'."
    exit 1
    ;;
esac
if [ "${MODE}" = "full" ]; then
  derived_expected=2
else
  derived_expected=1
fi
EXPECTED_RUNS_VALUE="${EXPECTED_RUNS:-$derived_expected}"
if [ -n "${EXPECTED_RUNS:-}" ] && [ "${EXPECTED_RUNS_VALUE}" -ne "${derived_expected}" ] 2>/dev/null; then
  EXPECTED_RUNS_VALUE="${derived_expected}"
fi
RUN_START_TIMEOUT_SEC="${E2E_RUN_START_TIMEOUT_SEC:-3600}"
RUN_COMPLETE_TIMEOUT_SEC="${E2E_COMPLETE_TIMEOUT_SEC:-3600}"
LAUNCH_GRACE_TIMEOUT_SEC="${E2E_LAUNCH_GRACE_TIMEOUT_SEC:-120}"
SIM_BOOT_TIMEOUT_SEC="${E2E_SIM_BOOT_TIMEOUT_SEC:-900}"
SIM_BOOT_POLL_SEC="${E2E_SIM_BOOT_POLL_SEC:-60}"
SIM_BOOT_ATTEMPTS="${E2E_SIM_BOOT_ATTEMPTS:-4}"
SIM_BOOT_RETRY_TIMEOUT_SEC="${E2E_SIM_BOOT_RETRY_TIMEOUT_SEC:-300}"
SIM_BOOT_RETRY_DELAY_SEC="${E2E_SIM_BOOT_RETRY_DELAY_SEC:-30}"
SIMCTL_COMMAND_TIMEOUT_SEC="${E2E_SIMCTL_COMMAND_TIMEOUT_SEC:-30}"
SIMCTL_LIST_TIMEOUT_SEC="${E2E_SIMCTL_LIST_TIMEOUT_SEC:-120}"
SIMCTL_LIST_ATTEMPTS="${E2E_SIMCTL_LIST_ATTEMPTS:-3}"
# Time for the launched app to load its bundle from Metro and start the test run.
RN_RUN_START_TIMEOUT_SEC="${E2E_RN_RUN_START_TIMEOUT_SEC:-300}"
RN_LAUNCH_ATTEMPTS="${E2E_RN_LAUNCH_ATTEMPTS:-3}"
# System services the tests do not use. See disable_unused_simulator_services.
UNUSED_SIMULATOR_SERVICES=(
  # Lock screen wallpapers and Home Screen widgets: dozens of extensions, re-launched in waves.
  com.apple.PosterBoard com.apple.chronod
  # Push, which keeps reconnecting, and background app services.
  com.apple.apsd com.apple.amsengagementd com.apple.email.maild com.apple.newsd
  com.apple.calaccessd com.apple.remindd com.apple.homed
  # Siri, Shortcuts, suggestions and Spotlight indexing.
  com.apple.assistantd com.apple.siriactionsd com.apple.linkd com.apple.suggestd
  com.apple.intelligenceplatformd com.apple.intelligenceflowd com.apple.searchd
  # Health and Fitness.
  com.apple.healthd com.apple.healthappd com.apple.fitcore com.apple.nanotimekitcompaniond
  # Photo library and media analysis.
  com.apple.assetsd com.apple.photoanalysisd com.apple.mediaanalysisd
)
COLLECTOR_TIMEOUT="${E2E_COLLECTOR_TIMEOUT:-90m}"

node packages/mobile-test-runner/dist/cli.js collect --host 127.0.0.1 --port 8137 --out artifacts/e2e --expected-runs "${EXPECTED_RUNS_VALUE}" --timeout "${COLLECTOR_TIMEOUT}" &
COLLECTOR_PID=$!

METRO_PID=""
CDV_PID=""

wait_for_completed() {
  expected="$1"
  start_time="$(date +%s)"
  while true; do
    # This is kinda a hacky way to check if the collector has completed all runs and exit early.
    completed="$(node -e "fetch('http://127.0.0.1:8137/health').then(r=>r.json()).then(j=>process.stdout.write(String(j.completed ?? ''))).catch(()=>{})" 2>/dev/null || true)"
    if [ -n "${completed}" ]; then
      if [ "${completed}" -ge "${expected}" ] 2>/dev/null; then
        echo "[e2e] collector completed runs=${completed}"
        break
      fi
    else
      if ! kill -0 "${COLLECTOR_PID}" 2>/dev/null; then
        completed="$(node -e "const fs=require('fs');const p='artifacts/e2e/summary.json';if(fs.existsSync(p)){const s=JSON.parse(fs.readFileSync(p,'utf8'));process.stdout.write(String(s.receivedRuns ?? ''));}" 2>/dev/null || true)"
        if [ -n "${completed}" ]; then
          if [ "${completed}" -ge "${expected}" ] 2>/dev/null; then
            echo "[e2e] collector completed runs=${completed} (summary)"
            break
          fi
        fi
        return 1
      fi
    fi
    now="$(date +%s)"
    if [ "$((now - start_time))" -gt "${RUN_COMPLETE_TIMEOUT_SEC}" ]; then
      echo "[e2e] WARNING: Timeout waiting for collector completion count >= ${expected}"
      return 1
    fi
    sleep 10
  done
  return 0
}

wait_for_runs() {
  expected="$1"
  timeout_sec="$2"
  launch_pid="$3"
  launch_name="$4"
  start_time="$(date +%s)"
  launch_exit_time=""
  while true; do
    runs="$(node -e "fetch('http://127.0.0.1:8137/health').then(r=>r.json()).then(j=>process.stdout.write(String(j.runs ?? ''))).catch(()=>{})" 2>/dev/null || true)"
    if [ -n "${runs}" ]; then
      if [ "${runs}" -ge "${expected}" ] 2>/dev/null; then
        echo "[e2e] collector runs=${runs}"
        break
      fi
    fi
    if [ -n "${launch_pid}" ] && ! kill -0 "${launch_pid}" 2>/dev/null; then
      if wait "${launch_pid}"; then
        launch_exit_time="$(date +%s)"
        launch_pid=""
      else
        launch_status=$?
        echo "[e2e] ERROR: ${launch_name} exited with status ${launch_status} before starting a test run."
        return 1
      fi
    fi
    now="$(date +%s)"
    if [ -n "${launch_exit_time}" ] && [ "$((now - launch_exit_time))" -gt "${LAUNCH_GRACE_TIMEOUT_SEC}" ]; then
      echo "[e2e] ERROR: ${launch_name} exited before starting a test run."
      return 1
    fi
    if [ "$((now - start_time))" -gt "${timeout_sec}" ]; then
      echo "[e2e] WARNING: Timeout waiting for collector runs >= ${expected}"
      return 1
    fi
    sleep 10
  done
  return 0
}

run_with_timeout() {
  local timeout_sec="$1"
  local command_pid kill_deadline start_time now status
  shift

  "$@" &
  command_pid=$!
  start_time="$(date +%s)"
  while kill -0 "${command_pid}" 2>/dev/null; do
    now="$(date +%s)"
    if [ "$((now - start_time))" -ge "${timeout_sec}" ]; then
      echo "[e2e] ERROR: Command timed out after ${timeout_sec}s: $*" >&2
      kill "${command_pid}" 2>/dev/null || true
      kill_deadline="$((now + 5))"
      while kill -0 "${command_pid}" 2>/dev/null; do
        now="$(date +%s)"
        if [ "${now}" -ge "${kill_deadline}" ]; then
          kill -9 "${command_pid}" 2>/dev/null || true
          break
        fi
        sleep 1
      done
      wait "${command_pid}" 2>/dev/null || true
      return 124
    fi
    sleep 1
  done

  if wait "${command_pid}"; then
    return 0
  else
    status=$?
    return "${status}"
  fi
}

# The first simctl call on a fresh runner can hang for over 120 seconds, so retry it.
simctl_list() {
  local attempt=1 output
  while [ "${attempt}" -le "${SIMCTL_LIST_ATTEMPTS}" ]; do
    if output="$(run_with_timeout "${SIMCTL_LIST_TIMEOUT_SEC}" xcrun simctl list "$@")"; then
      printf '%s\n' "${output}"
      return 0
    fi
    echo "[e2e] WARNING: simctl list attempt ${attempt}/${SIMCTL_LIST_ATTEMPTS} failed." >&2
    attempt=$((attempt + 1))
  done
  return 1
}

# Prints the simulator's state (Booted, Booting, Shutdown, ...), or nothing if it cannot be read.
# simctl can hang or fail transiently on hosted runners, so retry before giving up.
simulator_state() {
  local attempt state
  for attempt in 1 2 3; do
    state="$(run_with_timeout "${SIMCTL_COMMAND_TIMEOUT_SEC}" xcrun simctl list devices --json 2>/dev/null |
      SIM_ID="${SIM_ID}" node -e '
        const devices = Object.values(JSON.parse(require("node:fs").readFileSync(0)).devices).flat();
        const device = devices.find(d => d.udid === process.env.SIM_ID);
        if (device) process.stdout.write(device.state);
      ' 2>/dev/null)" || true
    if [ -n "${state}" ]; then
      printf '%s' "${state}"
      return 0
    fi
    [ "${attempt}" -lt 3 ] && sleep 5
  done
}

# Boots the simulator and waits until it is ready. Does nothing if it is already booted.
#
# Shortly after a runner starts, macOS can remount simulator runtime disk images under a new
# path. A boot sent during the remount fails, and a simulator booted from the old mount shuts
# down or never finishes booting. Each attempt therefore ends when the simulator is ready, found
# shut down, or past its deadline. Retries use the shorter SIM_BOOT_RETRY_TIMEOUT_SEC so the
# worst case stays well inside the job timeout.
boot_simulator() {
  local attempt=1
  local timeout_sec="${SIM_BOOT_TIMEOUT_SEC}"
  local deadline remaining state

  while [ "${attempt}" -le "${SIM_BOOT_ATTEMPTS}" ]; do
    echo "[e2e] Booting simulator ${SIM_ID} (attempt ${attempt}/${SIM_BOOT_ATTEMPTS})..."
    # Fails if the simulator is already booted or its runtime is mid-remount; bootstatus decides.
    run_with_timeout "${SIMCTL_COMMAND_TIMEOUT_SEC}" xcrun simctl boot "${SIM_ID}" || true

    deadline="$(( $(date +%s) + timeout_sec ))"
    while true; do
      # Wait in short slices so a simulator that shuts down mid-boot is noticed.
      remaining="$(( deadline - $(date +%s) ))"
      if [ "${remaining}" -le 0 ]; then
        break
      fi
      if [ "${remaining}" -gt "${SIM_BOOT_POLL_SEC}" ]; then
        remaining="${SIM_BOOT_POLL_SEC}"
      fi
      if run_with_timeout "${remaining}" xcrun simctl bootstatus "${SIM_ID}" 2>/dev/null; then
        return 0
      fi
      state="$(simulator_state)" || true
      if [ "${state}" = "Shutdown" ]; then
        break
      fi
      sleep 5
    done

    echo "[e2e] WARNING: Simulator ${SIM_ID} did not finish booting (state: ${state:-unknown})."
    run_with_timeout "${SIMCTL_COMMAND_TIMEOUT_SEC}" xcrun simctl shutdown "${SIM_ID}" >/dev/null 2>&1 || true
    attempt=$((attempt + 1))
    timeout_sec="${SIM_BOOT_RETRY_TIMEOUT_SEC}"
    if [ "${attempt}" -le "${SIM_BOOT_ATTEMPTS}" ]; then
      # Give an in-progress runtime remount time to settle before the next attempt.
      sleep "${SIM_BOOT_RETRY_DELAY_SEC}"
    fi
  done

  echo "[e2e] ERROR: Simulator ${SIM_ID} did not boot after ${SIM_BOOT_ATTEMPTS} attempts." >&2
  return 1
}

# Turns off the services in UNUSED_SIMULATOR_SERVICES for one simulator. Call it before the
# simulator first boots: once the services have started, stopping them is too late.
#
# A new iOS 27 simulator starts over 300 processes at its first boot. On a hosted macOS runner
# (3 cores, 7 GB) the load average then stays above 500 and the test app never gets to run.
#
# The simulator's launchd reads this file at every boot, and `simctl spawn <id> launchctl disable`
# writes to the same file. `simctl boot --disabledJob` does not reach services in the user domain.
disable_unused_simulator_services() {
  local sim_id="$1"
  local store="/private/var/tmp/com.apple.CoreSimulator.SimDevice.${sim_id}/disabled.plist"
  local service

  mkdir -p "$(dirname "${store}")"
  [ -f "${store}" ] || plutil -create xml1 "${store}"
  for service in "${UNUSED_SIMULATOR_SERVICES[@]}"; do
    /usr/libexec/PlistBuddy -c "Delete :${service}" "${store}" >/dev/null 2>&1 || true
    /usr/libexec/PlistBuddy -c "Add :${service} bool true" "${store}"
  done
}

# The file above is not a documented interface, so report when a simulator stops honoring it.
check_unused_simulator_services() {
  local sim_id="$1"
  local loaded service
  if ! loaded="$(run_with_timeout "${SIMCTL_COMMAND_TIMEOUT_SEC}" xcrun simctl spawn "${sim_id}" launchctl list)"; then
    echo "[e2e] WARNING: Failed to list the services of simulator ${sim_id}."
    return 0
  fi
  for service in "${UNUSED_SIMULATOR_SERVICES[@]}"; do
    if printf '%s\n' "${loaded}" | awk '{ print $3 }' | grep -Fxq "${service}"; then
      echo "[e2e] WARNING: ${service} is running in simulator ${sim_id} although it was disabled."
    fi
  done
}

configure_simulator_biometrics() {
  if xcrun simctl help 2>&1 | grep -q "biometric"; then
    xcrun simctl biometric enroll "${SIM_ID}" face || true
    xcrun simctl biometric enroll "${SIM_ID}" finger || true
  else
    echo "[e2e] simctl biometric is not available on this runner."
    # Fallback for older Xcode: toggle enrollment via notifyutil inside the simulator runtime.
    xcrun simctl spawn "${SIM_ID}" notifyutil -s com.apple.BiometricKit.enrollmentChanged "1" || true
    xcrun simctl spawn "${SIM_ID}" notifyutil -p com.apple.BiometricKit.enrollmentChanged || true
  fi
}

abort_with_logs() {
  echo "[e2e] Aborting due to missing collector completion."
  if [ -n "${CDV_PID:-}" ]; then
    kill "${CDV_PID}" || true
  fi
  kill "${COLLECTOR_PID}" || true
  if [ -n "${METRO_PID:-}" ]; then
    echo "[e2e] Stopping Metro..."
    kill "${METRO_PID}" || true
  fi
  # xcrun simctl spawn booted log show --style syslog --last 10m > artifacts/e2e/ios-simulator.log || true
  exit 1
}

install_rn_pods() {
  echo "[e2e] Installing RN iOS CocoaPods..."
  (
    cd testapp/ios
    COCOAPODS_DISABLE_STATS=1 \
      RCT_USE_RN_DEP=1 \
      RCT_USE_PREBUILT_RNCORE=1 \
      bundle exec pod install --repo-update --verbose
  )
}

# shellcheck source=scripts/ci/ios-compiler-cache.sh
source "$(dirname "${BASH_SOURCE[0]}")/../ci/ios-compiler-cache.sh"

install_and_launch_rn_app() {
  app_path="$1"
  bundle_id="$2"
  attempt=1

  while [ "${attempt}" -le "${RN_LAUNCH_ATTEMPTS}" ]; do
    echo "[e2e] Installing and launching RN iOS app (attempt ${attempt}/${RN_LAUNCH_ATTEMPTS})..."
    xcrun simctl terminate "${SIM_ID}" "${bundle_id}" >/dev/null 2>&1 || true
    xcrun simctl uninstall "${SIM_ID}" "${bundle_id}" >/dev/null 2>&1 || true

    if xcrun simctl install "${SIM_ID}" "${app_path}" &&
      xcrun simctl launch "${SIM_ID}" "${bundle_id}"; then
      return 0
    fi

    if [ "${attempt}" -lt "${RN_LAUNCH_ATTEMPTS}" ]; then
      echo "[e2e] WARNING: RN iOS launch failed; rebooting simulator before retry."
      run_with_timeout "${SIMCTL_COMMAND_TIMEOUT_SEC}" xcrun simctl shutdown "${SIM_ID}" >/dev/null 2>&1 || true
      if ! boot_simulator; then
        return 1
      fi
    fi

    attempt=$((attempt + 1))
  done

  echo "[e2e] ERROR: Failed to install and launch RN iOS app."
  return 1
}

SIM_ID=""
SIM_LINE=""
CORDOVA_SIM_TARGET=""
SIMULATOR_NEEDS_SETUP=false

pick_simulator_from_list() {
  local list="$1"
  local line
  line="$(printf '%s\n' "${list}" | grep -E 'iPhone' | head -n 1)"
  if [ -z "${line}" ]; then
    line="$(printf '%s\n' "${list}" | grep -E 'iPad' | head -n 1)"
  fi
  if [ -z "${line}" ]; then
    return 1
  fi
  SIM_LINE="${line}"
  SIM_ID="$(printf '%s\n' "${line}" | grep -oE '[A-F0-9-]{36}')"
  [ -n "${SIM_ID}" ]
}

# Prints "<udid> <device type> <name>" of a simulator on the active SDK's runtime.
find_sdk_runtime_simulator() {
  local available_json sdk_version runtime_id
  sdk_version="$(xcrun --sdk iphonesimulator --show-sdk-version)"
  runtime_id="com.apple.CoreSimulator.SimRuntime.iOS-${sdk_version//./-}"

  if ! available_json="$(simctl_list devices available --json)"; then
    echo "[e2e] ERROR: Failed to list available iOS simulators." >&2
    return 1
  fi

  if ! printf '%s\n' "${available_json}" |
    RUNTIME_ID="${runtime_id}" node -e '
      const devices = JSON.parse(require("node:fs").readFileSync(0)).devices[process.env.RUNTIME_ID] || [];
      const device = devices.find(d => d.deviceTypeIdentifier.includes(".iPhone-")) ||
        devices.find(d => d.deviceTypeIdentifier.includes(".iPad-"));
      if (!device) process.exit(1);
      process.stdout.write(`${device.udid} ${device.deviceTypeIdentifier.split(".").pop()} ${device.name}`);
    '; then
    echo "[e2e] No simulator matches the active iOS ${sdk_version} SDK." >&2
    return 1
  fi
}

# An app built with the active SDK should also run on that SDK's iOS version.
pick_sdk_runtime_simulator() {
  local simulator
  if ! simulator="$(find_sdk_runtime_simulator)"; then
    return 1
  fi
  SIM_ID="${simulator%% *}"
  SIM_LINE="${simulator#* }"
}

# Prints the UDID of every available simulator of a device type, one per line.
simulators_of_type() {
  local device_type="$1"
  local available_json
  if ! available_json="$(simctl_list devices available --json)"; then
    return 1
  fi
  printf '%s\n' "${available_json}" |
    DEVICE_TYPE="com.apple.CoreSimulator.SimDeviceType.${device_type}" node -e '
      const devices = Object.values(JSON.parse(require("node:fs").readFileSync(0)).devices).flat();
      for (const device of devices) {
        if (device.deviceTypeIdentifier === process.env.DEVICE_TYPE) console.log(device.udid);
      }
    '
}

resolve_cordova_sim_target() {
  if [ -n "${E2E_IOS_SIMULATOR_TARGET:-}" ]; then
    CORDOVA_SIM_TARGET="${E2E_IOS_SIMULATOR_TARGET}"
    return 0
  fi

  local simulator
  if ! simulator="$(find_sdk_runtime_simulator)"; then
    echo "[e2e] ERROR: No Cordova simulator target available."
    return 1
  fi
  simulator="${simulator#* }"
  CORDOVA_SIM_TARGET="${simulator%% *}"
}

if [ "${MODE}" = "rn" ] || [ "${MODE}" = "full" ]; then
  if ! booted_list="$(simctl_list devices booted)"; then
    echo "[e2e] ERROR: Failed to list booted iOS simulators."
    exit 1
  fi
  if pick_simulator_from_list "${booted_list}"; then
    echo "[e2e] Using booted simulator: ${SIM_LINE}"
  else
    if ! available_list="$(simctl_list devices available)"; then
      echo "[e2e] ERROR: Failed to list available iOS simulators."
      exit 1
    fi
    if pick_sdk_runtime_simulator || pick_simulator_from_list "${available_list}"; then
      echo "[e2e] Using simulator: ${SIM_LINE}"
      SIMULATOR_NEEDS_SETUP=true
    else
      echo "[e2e] WARNING: No available iOS simulator found."
    fi
  fi
  if [ -z "${SIM_ID}" ]; then
    echo "[e2e] ERROR: No iOS simulator UDID available for RN run."
    exit 1
  fi
else
  # ios-sim owns the target lifecycle; a global shutdown can hang on hosted runners.
  echo "[e2e] Cordova will manage simulator startup."
fi

if [ "${MODE}" = "cordova" ] || [ "${MODE}" = "full" ]; then
  if ! resolve_cordova_sim_target; then
    exit 1
  fi
  echo "[e2e] Using Cordova simulator target: ${CORDOVA_SIM_TARGET}"
  # Cordova picks the newest runtime that has this device type, so cover each of its simulators.
  if ! cordova_sim_ids="$(simulators_of_type "${CORDOVA_SIM_TARGET}")" || [ -z "${cordova_sim_ids}" ]; then
    echo "[e2e] WARNING: No ${CORDOVA_SIM_TARGET} simulator found to prepare."
  fi
  for cordova_sim_id in ${cordova_sim_ids}; do
    disable_unused_simulator_services "${cordova_sim_id}"
  done
fi

run_count=0

if [ "${MODE}" = "rn" ] || [ "${MODE}" = "full" ]; then
  yarn workspace testapp prepare:powerauth
  install_rn_pods

  yarn workspace testapp start:prepared &
  METRO_PID=$!

  # Keep compiler paths stable across fresh runners; DerivedData is never cached.
  RN_DERIVED_DATA_PATH="${E2E_RN_DERIVED_DATA_PATH:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/powerauth-rn-ios}"
  RN_BUILD_SETTINGS=("ARCHS=$(uname -m)")
  configure_rn_compiler_cache
  echo "[e2e] Building RN iOS app for a generic $(uname -m) simulator destination..."
  if ! xcodebuild \
    -workspace testapp/ios/testapp.xcworkspace \
    -scheme testapp \
    -configuration Debug \
    -destination "generic/platform=iOS Simulator" \
    -derivedDataPath "${RN_DERIVED_DATA_PATH}" \
    -showBuildTimingSummary \
    "${RN_BUILD_SETTINGS[@]}" \
    build; then
    echo "[e2e] ERROR: Failed to build the RN iOS app."
    abort_with_logs
  fi

  RN_APP_PATH="${RN_DERIVED_DATA_PATH}/Build/Products/Debug-iphonesimulator/testapp.app"
  if [ ! -d "${RN_APP_PATH}" ]; then
    echo "[e2e] ERROR: RN iOS build did not produce ${RN_APP_PATH}."
    abort_with_logs
  fi

  if ! RN_BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${RN_APP_PATH}/Info.plist")"; then
    echo "[e2e] ERROR: Failed to read the RN iOS bundle identifier."
    abort_with_logs
  fi

  # Boot only after the build: the first boot on a fresh runner can saturate the machine and
  # starve everything that runs next to it.
  if [ "${SIMULATOR_NEEDS_SETUP}" = true ]; then
    disable_unused_simulator_services "${SIM_ID}"
  fi
  if ! boot_simulator; then
    abort_with_logs
  fi
  if [ "${SIMULATOR_NEEDS_SETUP}" = true ]; then
    check_unused_simulator_services "${SIM_ID}"
    configure_simulator_biometrics
  fi

  if ! install_and_launch_rn_app "${RN_APP_PATH}" "${RN_BUNDLE_ID}"; then
    abort_with_logs
  fi

  run_count=$((run_count + 1))
  if ! wait_for_runs "${run_count}" "${RN_RUN_START_TIMEOUT_SEC}" "" "React Native iOS app"; then
    abort_with_logs
  fi
  if ! wait_for_completed "${run_count}"; then
    abort_with_logs
  fi
fi

if [ "${MODE}" = "cordova" ] || [ "${MODE}" = "full" ]; then
  echo "[e2e] Launching Cordova iOS..."
  yarn workspace com.wultra.pwatest freshIos --target="${CORDOVA_SIM_TARGET}" &
  CDV_PID=$!
  run_count=$((run_count + 1))

  if ! wait_for_runs "${run_count}" "${RUN_START_TIMEOUT_SEC}" "${CDV_PID}" "Cordova iOS launcher"; then
    abort_with_logs
  fi
  if ! wait_for_completed "${run_count}"; then
    abort_with_logs
  fi

  kill "${CDV_PID}" || true
fi

set +e
wait "${COLLECTOR_PID}"
COLLECTOR_EXIT=$?
set -e

if [ -n "${METRO_PID:-}" ]; then
  kill "${METRO_PID}" || true
fi

echo "[e2e] iOS simulator log capture disabled (logs can be very large)."
# xcrun simctl spawn booted log show --style syslog --last 10m > artifacts/e2e/ios-simulator.log || true

exit "${COLLECTOR_EXIT}"
