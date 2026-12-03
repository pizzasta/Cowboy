#!/usr/bin/env bash
# Web playtest build on Vercel (see vercel.json). Stamps the build with
# its commit and time, so Settings and the playtest menu show which build
# is being played.
set -euo pipefail
COMMIT="${VERCEL_GIT_COMMIT_SHA:-$(git rev-parse HEAD 2>/dev/null || echo unknown)}"
BRANCH="${VERCEL_GIT_COMMIT_REF:-$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)}"
BUILT="$(date -u '+%Y-%m-%d %H:%M UTC')"
VERSION="$(sed -n 's/^version:[[:space:]]*//p' pubspec.yaml)"
/tmp/yp-flutter/bin/flutter build web --release --no-web-resources-cdn \
  --dart-define=YP_LINDA_PLAYTEST=true \
  --dart-define=YP_COMMIT="$COMMIT" \
  --dart-define="YP_BUILT=$BUILT"
VOICES="$(ls build/web/assets/assets/audio | grep -c '^vo_' || true)"
cat > build/web/build_info.json <<JSON
{"version":"$VERSION","commit":"$COMMIT","branch":"$BRANCH","built":"$BUILT","voiceClips":$VOICES}
JSON
cat build/web/build_info.json
