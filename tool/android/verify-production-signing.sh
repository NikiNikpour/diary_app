#!/usr/bin/env bash
set -euo pipefail

expected="c4f7de1d66962b38f513813c59ee76127d994b9f1d9e07418fe5f2e4ef15808f"
verifier="$(dirname "$0")/ProductionSigning.java"

if [[ "$#" -eq 0 ]]; then
  : "${DIARY_PRODUCTION_SIGNING:?Production signing must be enabled}"
  [[ "$DIARY_PRODUCTION_SIGNING" == true ]]
  : "${CM_KEYSTORE_PATH:?Missing Codemagic keystore}"
  : "${CM_KEYSTORE_PASSWORD:?Missing Codemagic keystore password}"
  : "${CM_KEY_ALIAS:?Missing Codemagic key alias}"
  : "${CM_KEY_PASSWORD:?Missing Codemagic key password}"
  java "$verifier" "$expected"
  exit
fi

fail() {
  printf 'Signature verification failed: %s\n' "$*" >&2
  exit 1
}

export LC_ALL=C
apksigner=
for artifact in "$@"; do
  printf 'Verifying artifact: %s\n' "$artifact"
  [[ -f "$artifact" ]] || fail "Artifact does not exist: $artifact"
  [[ -r "$artifact" && -s "$artifact" ]] || fail "Artifact is unreadable or empty: $artifact"
  printf 'Artifact exists and is readable.\nExpected certificate SHA-256: %s\n' "$expected"
  case "$artifact" in
    *.apk)
      if [[ -z "$apksigner" ]]; then
        for sdk in "${ANDROID_SDK_ROOT:-}" "${ANDROID_HOME:-}"; do
          [[ -n "$sdk" ]] || continue
          # Gradle installs Build Tools 34.0.0 for this project.
          for candidate in "$sdk"/build-tools/*/apksigner "$sdk/build-tools/34.0.0/apksigner"; do
            [[ -f "$candidate" && -x "$candidate" ]] && apksigner="$candidate"
          done
          [[ -n "$apksigner" ]] && break
        done
        if [[ -z "$apksigner" ]] && ! apksigner="$(type -P apksigner)"; then
          fail "apksigner not found in Android SDK build-tools (ANDROID_SDK_ROOT=${ANDROID_SDK_ROOT:-unset}, ANDROID_HOME=${ANDROID_HOME:-unset}) or PATH"
        fi
      fi
      printf 'Verification tool: %s\n' "$apksigner"
      if result="$("$apksigner" verify --print-certs "$artifact" 2>&1)"; then
        actual="$(printf '%s\n' "$result" | awk '
          /^[[:space:]]*(Signer[[:space:]]+(#[0-9]+|\(.*\))|V[0-9]+([.][0-9]+)?[[:space:]]+Signer:)[[:space:]]+certificate SHA-256 digest:/ {
            sub(/^.*certificate SHA-256 digest:[[:space:]]*/, "")
            gsub(/[:[:space:]]/, "")
            print tolower($0)
          }
        ')"
      else
        status=$?
        printf '%s\n' "$result" >&2
        fail "apksigner exited with status $status for $artifact"
      fi
      if [[ -z "$actual" ]]; then
        printf '%s\n' "$result" >&2
        fail "apksigner reported no recognized APK signer SHA-256 digest for $artifact"
      fi
      while IFS= read -r digest; do
        printf 'Actual certificate SHA-256: %s\n' "$digest"
        [[ "$digest" =~ ^[0-9a-f]{64}$ ]] || fail "Malformed APK signer SHA-256 digest for $artifact"
        [[ "$digest" == "$expected" ]] || fail "APK signer certificate does not match the production certificate for $artifact"
      done <<< "$actual"
      printf 'APK signature verified: %s\n' "$artifact"
      ;;
    *.aab)
      java_path="$(type -P java)" || fail "Java is required for AAB signature verification"
      printf 'Verification tool: %s (JDK JarFile verifier)\n' "$java_path"
      "$java_path" "$verifier" "$expected" "$artifact" || fail "JAR signature or certificate check failed for $artifact"
      ;;
    *)
      fail "Unsupported artifact: $artifact"
      ;;
  esac
done
