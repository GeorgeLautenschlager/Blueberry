#!/usr/bin/env bash
# android-test.sh — Run Android tests (unit or instrumented)
# Usage: bash scripts/android-test.sh [type]
#   type: unit (default), instrumented
set -euo pipefail

TARGET="${1:-unit}"
GRADLE="./gradlew"

if [ ! -f "$GRADLE" ]; then
    echo "[ERROR] Gradle wrapper not found. Are you in an Android project directory?"
    exit 1
fi

echo "=== Android Tests ==="
echo "Type: $TARGET"
echo ""

case "$TARGET" in
    unit)
        echo "[TEST] Running unit tests (JVM)..."
        $GRADLE test
        echo ""
        echo "[DONE] Unit tests complete."
        ;;

    instrumented)
        # Check for connected devices/emulators
        if ! adb devices | grep -q "device$"; then
            echo "[WARN] No Android device or emulator connected."
            echo ""
            echo "To run instrumented tests, you need:"
            echo "  1. A physical device with USB debugging enabled, OR"
            echo "  2. An running emulator (see AGENTS.md section 4)"
            echo ""
            echo "Starting headless emulator..."

            # Try to find or create an AVD
            AVD_NAME="Pixel_6_API_34"
            if ! avdmanager list avd -c | grep -q "$AVD_NAME"; then
                echo "[INFO] Creating AVD: $AVD_NAME"
                avdmanager create avd -n "$AVD_NAME" \
                    -k "system-images;android-34;default;x86_64" \
                    --force 2>&1 | tail -3
            fi

            echo "[INFO] Starting emulator (headless)..."
            emulator -avd "$AVD_NAME" -no-audio -no-window -gpu swiftshader_indirect &
            EMU_PID=$!

            # Wait for boot (up to 5 minutes)
            echo "[WAIT] Waiting for emulator to boot..."
            adb wait-for-device shell 'getprop sys.boot_completed' 2>/dev/null || true
            sleep 10
            if adb shell getprop sys.boot_completed 2>/dev/null | grep -q "1"; then
                echo "[OK] Emulator booted."
            else
                echo "[WARN] Emulator may still be starting. Tests might fail."
            fi

            # Run tests
            $GRADLE connectedAndroidTest

            # Cleanup: kill emulator after a grace period
            sleep 30
            echo "[INFO] Shutting down emulator..."
            adb emu kill 2>/dev/null || kill $EMU_PID 2>/dev/null || true
        else
            echo "[TEST] Running instrumented tests on connected device..."
            $GRADLE connectedAndroidTest
        fi

        echo ""
        echo "[DONE] Instrumented tests complete."
        ;;

    *)
        echo "Usage: bash scripts/android-test.sh [unit|instrumented]"
        exit 1
        ;;
esac
