#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

application_id="$(tr -d '\r\n' < tool/android/application-id.txt)"
[[ "$application_id" =~ ^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$ ]]
grep -qx 'name: diary_app' pubspec.yaml
grep -qx 'version: 1.0.0+1' pubspec.yaml

if [[ -d android ]]; then
  test -f android/app/build.gradle.kts
  test -f android/gradlew
else
  temp="$(mktemp -d)"
  trap 'rm -rf "$temp"' EXIT
  flutter create --platforms=android --android-language=kotlin --no-pub \
    --project-name diary_app --org com.nikinikpour "$temp/diary_app"
  cp -R "$temp/diary_app/android" android

  # Use the committed Android overlays in place of the generated app files.
  find android/app/src/main/kotlin -name MainActivity.kt -delete
  cp -R tool/android/overlay/. android/
  package_path="${application_id//.//}"
  activity="android/app/src/main/kotlin/$package_path/MainActivity.kt"
  mkdir -p "$(dirname "$activity")"
  sed "s/@APP_ID@/$application_id/g" tool/android/MainActivity.kt.in > "$activity"
fi

if [[ -f design/welcome_background.png && ! -f assets/images/welcome_background.png ]]; then
  cp design/welcome_background.png assets/images/welcome_background.png
fi
