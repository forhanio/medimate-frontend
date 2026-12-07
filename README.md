# MediMate Android Application

Flutter/Dart client for MediMate medication and healthcare management. The
Node.js API is maintained as a separate project in [`../medimate_backend`](https://github.com/forhanio/medimate-backend/tree/dev) in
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

See the [final submission status](https://github.com/forhanio/medimate-backend/blob/dev/docs/FINAL_SUBMISSION_STATUS.md)
for verified test results, feature maturity, and outstanding blockers.

For a safe local development demo, start the API using the backend's
[local demo guide](https://github.com/forhanio/medimate-backend/blob/dev/docs/LOCAL_DEMO.md). The API, Android
client, and Firebase project must use the same development environment.
Starting the API does not provide cloud hosting or make the service available
when the developer machine is off.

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

These Robolectric tests cover notification permissions, refill
deduplication and restock, account cleanup, alarm updates, exact-alarm access
changes and boot recovery. The dashboard uses precise timing when Android
allows it and approximate alarms otherwise. Users can open **Alarms &
reminders** from the dashboard after granting notification permission.
Android idle modes, permission changes and vendor battery policies can
still affect delivery. Sync after changing a schedule or returning to the
app after a long gap to refresh the bounded reminder plan.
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

## Build signed Android artifacts

The build uses the existing keystore configured in `android/key.properties`.
Place the Firebase Android configuration for the requested flavor under
`android/app/src/<flavor>/google-services.json`. Production requires its own
Firebase project and a matching HTTPS API. The staging package ID ends in
`.staging`.

```bash
flutter pub get
MEDIMATE_API_BASE_URL=https://YOUR_STAGING_HOST bash scripts/build-android-release.sh staging
MEDIMATE_API_BASE_URL=https://YOUR_PRODUCTION_HOST bash scripts/build-android-release.sh production
```

Find the APK under `build/app/outputs/flutter-apk/` and the AAB under
`build/app/outputs/bundle/<flavor>Release/`. Verify the APK with `apksigner
verify` and the AAB with `jarsigner -verify`. Run the device smoke test before
distribution. Keep passwords,
keystores, service-account files, or Firebase private credentials in Git or
build logs.

## v1.0 acceptance limitations

The staged release leaves FCM registration and embedded Google Maps off by
default. For an approved development target, set `MEDIMATE_PUSH_ENABLED=true`
for the build after configuring the corresponding backend device routes.
For an approved Maps SDK key, place `MEDIMATE_MAPS_API_KEY` in
`android/local.properties` and set `MEDIMATE_EMBEDDED_GOOGLE_MAP=true` for
the build. OpenStreetMap and the external Maps search still work without the
embedded SDK.

- Automated tests and analysis are not a substitute for connected-device
  smoke tests.
- Stable HTTPS hosting, a signed APK, production Firebase configuration,
  prescription storage readiness, and backup/restore remain release gates.
- Local reminders are Android-only and require notification permission.
- Do not present the app as medical advice or a replacement for a clinician.
