#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

flavor="${1:-}"
case "$flavor" in
  staging) entrypoint=lib/main_staging.dart; package_id=com.forhan.medimate_app.staging ;;
  production) entrypoint=lib/main.dart; package_id=com.forhan.medimate_app ;;
  *) echo "Usage: MEDIMATE_API_BASE_URL=https://your-api-host bash scripts/build-android-release.sh staging|production" >&2; exit 2 ;;
esac

api_url="${MEDIMATE_API_BASE_URL:-}"
if [[ ! "$api_url" =~ ^https://[a-zA-Z0-9.-]+(:[0-9]+)?/?$ ]]; then
  echo 'Set MEDIMATE_API_BASE_URL to the HTTPS origin of the matching MediMate API.' >&2
  exit 2
fi
if [[ ! -f "android/app/src/$flavor/google-services.json" || ! -f android/key.properties ]]; then
  echo 'The flavor-specific google-services.json and android/key.properties are required.' >&2
  exit 2
fi

flags=(--no-pub --release --flavor "$flavor" --target "$entrypoint" "--dart-define=MEDIMATE_API_BASE_URL=$api_url" "--dart-define=MEDIMATE_ANDROID_PACKAGE=$package_id")
if [[ "${MEDIMATE_EMBEDDED_GOOGLE_MAP:-false}" == "true" ]]; then
  if [[ ! -f android/local.properties ]] ||
      ! grep -Eq '^[[:space:]]*MEDIMATE_MAPS_API_KEY[[:space:]]*=[[:space:]]*AIza[[:alnum:]_-]{30,}[[:space:]]*$' android/local.properties; then
    echo 'Embedded Maps requires the approved restricted Android key in android/local.properties.' >&2
    exit 2
  fi
  flags+=(--dart-define=MEDIMATE_EMBEDDED_GOOGLE_MAP=true)
fi
if [[ "${MEDIMATE_PUSH_ENABLED:-false}" == "true" ]]; then
  flags+=(--dart-define=MEDIMATE_PUSH_ENABLED=true)
fi
flutter build apk "${flags[@]}"
flutter build appbundle "${flags[@]}"
