#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")/.."

flavor="${1:-}"
case "$flavor" in
  staging) entrypoint=lib/main_staging.dart ;;
  production) entrypoint=lib/main.dart ;;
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

flags=(--no-pub --release --flavor "$flavor" --target "$entrypoint" "--dart-define=MEDIMATE_API_BASE_URL=$api_url")
flutter build apk "${flags[@]}"
flutter build appbundle "${flags[@]}"
