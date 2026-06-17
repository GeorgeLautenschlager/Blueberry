#!/usr/bin/env bash
# android-build.sh — Build Android app (debug APK, release APK, or AAB)
# Usage: bash scripts/android-build.sh [target]
#   target: apk (default), apk-release, aab
set -euo pipefail

TARGET="${1:-apk}"
GRADLE="./gradlew"

if [ ! -f "$GRADLE" ]; then
    echo "[ERROR] Gradle wrapper not found. Are you in an Android project directory?"
    echo "  Expected: $(pwd)/gradlew"
    exit 1
fi

echo "=== Android Build ==="
echo "Target: $TARGET"
echo ""

case "$TARGET" in
    apk)
        echo "[BUILD] Debug APK..."
        $GRADLE assembleDebug
        OUTPUT=$(find app/build/outputs/apk/debug -name "*.apk" -type f 2>/dev/null | head -1)
        if [ -n "$OUTPUT" ]; then
            SIZE=$(du -h "$OUTPUT" | cut -f1)
            echo ""
            echo "[DONE] Debug APK: $OUTPUT ($SIZE)"
        fi
        ;;

    apk-release)
        echo "[BUILD] Release APK (unsigned)..."
        $GRADLE assembleRelease
        OUTPUT=$(find app/build/outputs/apk/release -name "*.apk" -type f 2>/dev/null | head -1)
        if [ -n "$OUTPUT" ]; then
            SIZE=$(du -h "$OUTPUT" | cut -f1)
            echo ""
            echo "[DONE] Release APK: $OUTPUT ($SIZE)"
            echo "Note: This APK is unsigned. Sign it before distribution."
        fi
        ;;

    aab)
        echo "[BUILD] Android App Bundle (for Play Store)..."
        $GRADLE bundleRelease
        OUTPUT=$(find app/build/outputs/bundle/release -name "*.aab" -type f 2>/dev/null | head -1)
        if [ -n "$OUTPUT" ]; then
            SIZE=$(du -h "$OUTPUT" | cut -f1)
            echo ""
            echo "[DONE] App Bundle: $OUTPUT ($SIZE)"
        fi
        ;;

    *)
        echo "Usage: bash scripts/android-build.sh [apk|apk-release|aab]"
        exit 1
        ;;
esac
