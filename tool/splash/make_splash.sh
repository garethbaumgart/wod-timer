#!/usr/bin/env bash
# Regenerates the launch splash: the home WOD. wordmark (bundled Outfit
# ExtraBold, white WOD, #00FF88 period) as assets/splash/splash.png
# (1024px) and splash_android12.png (1152px, smaller mark so the whole
# wordmark fits inside the circle Android 12+ masks to), then writes the
# native assets per the flutter_native_splash block in pubspec.yaml.
#
#   tool/splash/make_splash.sh            # PNGs and native assets
#   tool/splash/make_splash.sh --png-only # PNGs only
#
# Needs ImageMagick 7 (magick). Do not commit the Info.plist reformat that
# flutter_native_splash:create makes (whitespace plus a redundant
# UIStatusBarHidden: false).
set -euo pipefail

cd "$(dirname "$0")/../.."

F=assets/fonts/Outfit-ExtraBold.ttf
OUT=assets/splash
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

magick -background none -fill white -font "$F" -pointsize 420 -kerning -10 label:"WOD" "$TMP/w.png"
magick -background none -fill "#00FF88" -font "$F" -pointsize 420 label:"." "$TMP/d.png"
# Trim the period's left side bearing so the dot sits as tight as on the home screen.
magick "$TMP/d.png" -gravity West -background none -chop 12x0 "$TMP/d-tight.png"
magick "$TMP/w.png" "$TMP/d-tight.png" +append -trim +repage -background none "$TMP/wordmark.png"
magick "$TMP/wordmark.png" -resize 880x -background none -gravity center -extent 1024x1024 "$OUT/splash.png"
magick "$TMP/wordmark.png" -resize 640x -background none -gravity center -extent 1152x1152 "$OUT/splash_android12.png"

if [[ "${1:-}" != "--png-only" ]]; then
  fvm dart run flutter_native_splash:create
fi
