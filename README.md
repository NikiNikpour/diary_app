# دفتر خاطره‌ها · Diary App

An offline Persian Android diary for writing, organizing, and revisiting memories with original photos. The Android application ID is `com.nikinikpour.diaryapp`, the version name is `1.0.0`, and the version code is `1`.

## Architecture

- `lib/app` contains the Material 3 theme, Persian localization, GoRouter tab shell, and lifecycle privacy gate.
- `lib/core` contains Drift tables and DAOs, managed storage, Persian text and calendar utilities, and Riverpod providers.
- `lib/features` groups onboarding, memories, categories, settings, backup, and security. Memory and category widgets consume repository interfaces and domain entities. DAOs, generated Drift records, and mappers stay in infrastructure and data code.
- `lib/shared/widgets` contains reusable status, dialog, category, and photo widgets.
- `test` covers data, filesystem storage, backups, PIN verification, and navigation and screen behavior.
- `tool/android` contains the Android overlay, activity template, launcher icon, and application ID.

The app opens one SQLite database on a background isolate. Riverpod exposes streams from the repositories to the UI. The GoRouter shell preserves each tab while detail, edit, category, photo and backup routes are pushed above it.

Direct package versions are pinned in [pubspec.yaml](pubspec.yaml). Core pins include Drift and Drift Dev 2.26.1, Riverpod 2.6.1, GoRouter 15.1.2, image_picker 1.1.2, shamsi_date 1.0.4, persian_datetime_picker 3.1.0, shared_preferences 2.5.3, flutter_secure_storage 9.2.4, cryptography 2.7.0, archive 3.6.1, file_picker 10.2.0 and share_plus 11.0.0.

## Database and photos

| Table | Fields and relations |
| --- | --- |
| `categories` | ID, name, unique normalized name, color, icon key, creation and update times |
| `memories` | ID, title, description, Gregorian date-only value, nullable category, favorite, creation and update times |
| `memory_images` | ID, cascading memory reference, unique managed relative path, sort order, creation time |

Schema version 1 enables foreign keys and creates indexes for date and ID order, category, favorites, and photo order. The six default categories are inserted only on database creation. Add explicit, incremental Drift migrations and migration tests when introducing a new schema version. Memory dates use `YYYY-MM-DD` and are displayed and edited in Jalali. Timestamps are written in UTC.

SQLite and photos live in the Android app support directory. New photos are copied under `staging/` with UUID filenames and promoted to `memory_images/` before metadata commits. Failed writes remove promoted copies, while the editor retains staging files for retry. A successful commit allows replaced files to be deleted. Startup reconciles abandoned staging files and unreferenced managed files. Thumbnails use bounded decoded image sizes and Flutter's image cache. Photo picking and capture use system UI.

## Backup format

A version 1 backup is a single ZIP with stored entries. It has a 100 MiB total limit and at most 2,000 entries.

| Entry | Contents |
| --- | --- |
| `manifest.json` | `version`, `schema`, and UTC `createdAt` |
| `data.json` | Arrays for `categories`, `memories`, and `images` using Drift JSON field names. Timestamp fields are epoch milliseconds. |
| `images/<relativePath>` | One entry with the original bytes for every image record |

Restore validates the archive headers, CRCs, format and schema versions, records, relationships, and image references. It promotes photos under fresh names and replaces diary rows in one SQLite transaction. Previous files are retained until the transaction commits. Restore requires confirmation. Only diary data is exported. PIN settings and onboarding preferences stay on the current installation.

## Privacy and recovery

The optional 4–8 digit PIN gates app access. Android secure storage holds a random salt and PBKDF2-HMAC-SHA256 verifier. Verification applies an increasing in-process delay after repeated failures, which restarts with the process. Opening the app after backgrounding requires verification when the lock is enabled. Android blocks screen capture and recent-app snapshots of the diary.

The PIN does not encrypt SQLite, photos, or ZIP exports. Shared or saved backups contain private data in plaintext. Keep a backup somewhere you control. A forgotten PIN cannot be reset in the app. Clearing app data or reinstalling erases the local diary and PIN, after which a previously exported backup can be restored.

## Development and Codemagic

Use Flutter **3.32.8**, Java **17**, and Flutter's Android SDK and NDK requirements. The app's minimum Android API is 23. Run these commands from the project root in Bash on a machine with the toolchain, or run the configured Codemagic workflow.

```sh
bash tool/android-bootstrap.sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
dart format lib test
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --reporter expanded --timeout 60s
flutter build apk --debug
```

The bootstrap generates Android in a temporary directory with the pinned Flutter template and copies only the Android scaffold. It applies the committed manifest, Gradle configuration, and launcher icon and writes the activity using the application ID. When the scaffold already exists, it refreshes the app's Gradle configuration from the overlay. Keep persistent Android changes in the overlay and validate them from a fresh checkout. To change identity, edit `tool/android/application-id.txt` and bootstrap from a clean checkout so the Kotlin package is regenerated.

Push the source to a repository you control, connect it to Codemagic, and select the `diary-android-debug` workflow from `codemagic.yaml`. The workflow bootstraps Android, resolves packages, generates Drift code, formats and checks the checkout, analyzes, tests, and builds. Download `build/app/outputs/flutter-apk/app-debug.apk` from the successful build's artifacts. Commit the resolved `pubspec.lock` after the first successful dependency resolution to pin transitive versions for subsequent builds. [Codemagic Flutter workflows](https://docs.codemagic.io/yaml-basic-configuration/building-a-flutter-app/)

### Android release builds for phone testing

Run **Android Release Build (Debug-signed testing)** (`android-release`). It bootstraps Android, installs dependencies, generates Drift code, analyzes the app, and runs the full test suite before building APKs. The release commands retain Flutter's default AOT compilation, icon tree shaking, and Android code and resource shrinking. Gradle signs both APK sets with Android's standard debug key. These APKs are for installation and performance testing only. Store publishing requires the approved production key.

| APK | Codemagic artifact path |
| --- | --- |
| Universal | `build/release-apks/universal/diary-app-release-debug-signed.apk` |
| ARM 32-bit | `build/release-apks/split/diary-app-armeabi-v7a-release-debug-signed.apk` |
| ARM 64-bit | `build/release-apks/split/diary-app-arm64-v8a-release-debug-signed.apk` |
| x86 64-bit | `build/release-apks/split/diary-app-x86_64-release-debug-signed.apk` |

Android requires matching signing certificates for in-place updates. If installation fails because a copy signed with a different key is already installed, export a diary backup before uninstalling it.

### Production signing in Codemagic

When an approved production keystore is available, upload it under **Team settings → Code signing identities → Android keystores** as `diary-android-production`. Enter the passwords and key alias in Codemagic and keep an offline copy of the keystore for future updates. [Codemagic Android signing](https://docs.codemagic.io/yaml-code-signing/signing-android/)

Create a separate `android-release-production` workflow based on `android-release`. Keep the build and verification steps, and configure its environment as follows.

```yaml
environment:
  flutter: 3.32.8
  java: 17
  vars:
    DIARY_PRODUCTION_SIGNING: "true"
  android_signing:
    - diary-android-production
```

In the production workflow, update both staging scripts and artifact paths to use a separate directory such as `build/production-apks/` and drop the `-debug-signed` filename suffix. With production signing enabled, Gradle requires all four `CM_*` signing variables and the keystore file. Before publishing, use `apksigner verify --print-certs` to match each APK's certificate fingerprint against the approved production certificate.

## Assets and verification

The welcome and PIN screens share `assets/images/welcome_background.webp`. The tab shell and internal pages use the fixed `assets/images/app_background.webp` wallpaper behind transparent scaffolds. The original PNGs and UI reference are in `design/`, outside the runtime asset list. The photo viewer has a black canvas. Material, Cupertino, and Persian date picker typography use the bundled Vazirmatn 33.003 faces in weights 400, 500, 600, and 700. The upstream SIL OFL 1.1 license is included in `assets/fonts/OFL.txt`. [Vazirmatn v33.003](https://github.com/rastikerdar/vazirmatn/releases/tag/v33.003)

Widget tests use one in-memory Drift database per test. They unmount the Riverpod scope and flush its disposal before closing the database. Drift closes query streams synchronously in these tests, and the filesystem and backup integration tests continue to exercise the production asynchronous operations. Widget tests have a 30-second timeout and a 2-second simulated frame-settling limit. Codemagic uses expanded reporting, a 60-second default test timeout, and a 5-minute limit for the entire test command.

After Codemagic builds the APKs, install the universal APK and a matching split APK for device smoke testing. Check onboarding and Persian RTL typography, PIN setup and re-entry after backgrounding, memory creation and editing with picked and captured photos, persistence after relaunch, and backup export, sharing, and restore. These checks cover SQLite, secure storage, and the Android plugins in the shrunk release build.
