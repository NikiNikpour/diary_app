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

sdk="${ANDROID_SDK_ROOT:-${ANDROID_HOME:?Android SDK is unavailable}}"
apksigner="$(find "$sdk/build-tools" -type f -name apksigner | sort | tail -n 1)"
test -x "$apksigner"
for artifact in "$@"; do
  case "$artifact" in
    *.apk)
      result="$("$apksigner" verify --print-certs "$artifact")"
      actual="$(printf '%s\n' "$result" | sed -n 's/^Signer #[0-9][0-9]* certificate SHA-256 digest: //p')"
      if [[ "$actual" != "$expected" ]]; then
        printf 'APK signing certificate mismatch: %s\n' "$artifact" >&2
        exit 1
      fi
      printf 'APK signature verified: %s (%s)\n' "$artifact" "$actual"
      ;;
    *.aab)
      java "$verifier" "$expected" "$artifact"
      ;;
    *)
      printf 'Unsupported artifact: %s\n' "$artifact" >&2
      exit 1
      ;;
  esac
done
