#!/usr/bin/env bash
# android-ci.sh — Full CI pipeline for Android builds and tests
# Usage: bash scripts/android-ci.sh
set -euo pipefail

GRADLE="./gradlew"
EXIT_CODE=0

echo "========================================="
echo "  Android CI Pipeline"
echo "========================================="
echo ""

# Step 1: Verify environment
echo "[STEP 1/4] Verifying environment..."
if ! command -v java &>/dev/null; then
    echo "[FAIL] Java not found. Cannot proceed."
    exit 1
fi
if [ ! -f "$GRADLE" ]; then
    echo "[FAIL] Gradle wrapper not found at $GRADLE"
    exit 1
fi
echo "  OK: Java $(java -version 2>&1 | head -1)"
echo ""

# Step 2: Build debug APK
echo "[STEP 2/4] Building debug APK..."
if ! $GRADLE assembleDebug --console=plain 2>&1; then
    echo "[FAIL] Debug build failed."
    EXIT_CODE=1
else
    APK=$(find app/build/outputs/apk/debug -name "*.apk" -type f 2>/dev/null | head -1)
    if [ -n "$APK" ]; then
        SIZE=$(du -h "$APK" | cut -f1)
        echo "  OK: $APK ($SIZE)"
    fi
fi
echo ""

# Step 3: Run unit tests
echo "[STEP 3/4] Running unit tests..."
if ! $GRADLE test --console=plain 2>&1; then
    echo "[FAIL] Unit tests failed."
    EXIT_CODE=1
else
    echo "  OK: All unit tests passed."
fi
echo ""

# Step 4: (Optional) Run instrumented tests if device/emulator available
echo "[STEP 4/4] Checking for connected devices..."
if adb devices | grep -q "device$"; then
    echo "  Device found. Running instrumented tests..."
    if ! $GRADLE connectedAndroidTest --console=plain 2>&1; then
        echo "[WARN] Instrumented tests failed (non-fatal)."
    else
        echo "  OK: All instrumented tests passed."
    fi
else
    echo "  No device found. Skipping instrumented tests."
fi
echo ""

# Summary
echo "========================================="
if [ $EXIT_CODE -eq 0 ]; then
    echo "  CI PASSED"
else
    echo "  CI FAILED — check logs above"
fi
echo "========================================="

exit $EXIT_CODE
