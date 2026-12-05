# MediMate Android Application

Flutter/Dart client for MediMate medication and healthcare management. The
Node.js API is maintained as a separate project in `../medimate_backend` in
the supplied combined workspace.

## Current scope

The app contains authentication and email verification, profile/patient and
medicine workflows, dose schedules and history, prescription views, local
Android reminders, pharmacy discovery/maps, community, and outcome reports.
Several integrations still require live staging/device acceptance.

The AI Health Assistant has an authenticated chat flow and asks consent before
sending a question to the backend's configured AI provider. Do not enter
identifying health information; provider configuration and clinical safety
acceptance are not verified. The admin dashboard is available only to Firebase
UIDs allowlisted by the backend and supports community reports and audited
content/account moderation. TFLite medicine recognition is blocked until a
real validated model and licensed evaluation dataset are available.

See the [shared project status and release tracker](../medimate_backend/docs/PROJECT_STATUS_AND_RELEASE_READINESS.md)
for verified test results, feature maturity, and outstanding blockers.

## Requirements

- Flutter and Dart versions compatible with `pubspec.yaml`
- Android SDK/toolchain
- Access to a MediMate backend and the appropriate Firebase project

## Setup and local checks

```bash
cd medimate_app
flutter pub get
flutter analyze
flutter test
```

The Firebase Android configuration is flavor-specific. The staging entry
point is `lib/main_staging.dart`; keep Firebase configuration and API keys out
of source control when they are private. Configure the matching backend
Firebase project before attempting sign-in.

## Native Android tests

From `medimate_app/android`, run:

```bash
./gradlew :app:testStagingDebugUnitTest
```

These Robolectric tests cover notification permission gating, refill
deduplication and restock behavior, account cleanup, dose alarm updates, and
boot recovery. They do not verify Android permission UI, real background
delivery, reboot behavior on a device, or OEM battery restrictions.
The approval-gated device procedure is in
[`docs/ANDROID_NOTIFICATION_DEVICE_ACCEPTANCE.md`](docs/ANDROID_NOTIFICATION_DEVICE_ACCEPTANCE.md).

## Run a staging build

The API URL is a compile-time value. Replace the example hostname with the
HTTPS staging API actually provisioned for your environment:

```bash
flutter run \
  --flavor staging \
  --target lib/main_staging.dart \
  --dart-define=MEDIMATE_API_BASE_URL=https://YOUR_STAGING_HOST
```

Do not use a placeholder hostname for acceptance testing. Android release
builds require HTTPS; debug builds can use local development settings, but the
Android manifest disables cleartext network traffic.

## Build a signed staging APK

The Android Gradle configuration expects local signing properties in
`android/key.properties` and a keystore that is not committed. Provide the
real HTTPS staging API URL:

```bash
flutter build apk \
  --flavor staging \
  --target lib/main_staging.dart \
  --release \
  --dart-define=MEDIMATE_API_BASE_URL=https://YOUR_STAGING_HOST
```

The output is normally under
`build/app/outputs/flutter-apk/app-staging-release.apk`. Verify the APK
signature and test on a device before distribution. Never place passwords,
keystores, service-account files, or Firebase private credentials in Git or
build logs.

## v1.0 acceptance limitations

- Automated tests and analysis are not a substitute for connected-device
  smoke tests.
- Stable HTTPS hosting, a signed APK, production Firebase configuration,
  prescription storage readiness, and backup/restore remain release gates.
- Local reminders are Android-only and require notification permission.
- Do not present the app as medical advice or a replacement for a clinician.
