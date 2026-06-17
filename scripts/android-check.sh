#!/usr/bin/env bash
# android-check.sh — Verify Android toolchain is properly set up
# Usage: bash scripts/android-check.sh
set -euo pipefail

SDK_ROOT="${ANDROID_HOME:-$HOME/Android/Sdk}"
CMDLINE_DIR="$SDK_ROOT/cmdline-tools/latest"
PASS=0
FAIL=0

check() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  [OK] $desc"
        ((PASS++))
    else
        echo "  [FAIL] $desc"
        ((FAIL++))
    fi
}

check_dir() {
    local desc="$1"
    local path="$2"
    if [ -d "$path" ]; then
        echo "  [OK] $desc ($path)"
        ((PASS++))
    else
        echo "  [FAIL] $desc — not found at $path"
        ((FAIL++))
    fi
}

echo "=== Android Toolchain Check ==="
echo ""

# Java
JAVA_VER=$(java -version 2>&1 | head -1 || true)
if [[ "$JAVA_VER" == *"17"* ]] || [[ "$JAVA_VER" == *"21"* ]]; then
    echo "  [OK] Java: $JAVA_VER"
    ((PASS++))
else
    echo "  [FAIL] Java version — need 17+, got: ${JAVA_VER:-not installed}"
    ((FAIL++))
fi

# ANDROID_HOME
if [ -n "${ANDROID_HOME:-}" ]; then
    echo "  [OK] ANDROID_HOME=$ANDROID_HOME"
    ((PASS++))
else
    echo "  [WARN] ANDROID_HOME not set (will use $SDK_ROOT)"
    export ANDROID_HOME="$SDK_ROOT"
fi

# SDK root directory
check_dir "Android SDK root" "$SDK_ROOT"

# cmdline-tools
if [ -d "$CMDLINE_DIR/bin/sdkmanager" ]; then
    echo "  [OK] sdkmanager found"
    ((PASS++))
else
    echo "  [FAIL] sdkmanager not found at $CMDLINE_DIR/bin/"
    ((FAIL++))
fi

# adb
if command -v adb &>/dev/null; then
    ADB_VER=$(adb version 2>&1 | head -1)
    echo "  [OK] adb: $ADB_VER"
    ((PASS++))
else
    echo "  [FAIL] adb not found in PATH"
    ((FAIL++))
fi

# Gradle wrapper (if in a project directory)
if [ -f "./gradlew" ]; then
    echo "  [OK] Gradle wrapper present (./gradlew)"
    ((PASS++))
else
    echo "  [INFO] No Gradle wrapper found — not in an Android project?"
fi

# Installed SDK packages
if command -v sdkmanager &>/dev/null; then
    INSTALLED=$(sdkmanager --list_installed 2>/dev/null | grep -c "^" || true)
    if [ "$INSTALLED" -gt 0 ]; then
        echo "  [OK] $INSTALLED SDK package(s) installed"
        ((PASS++))
    else
        echo "  [WARN] No SDK packages installed — run android-setup.sh"
        ((FAIL++))
    fi
fi

# Emulator (optional but useful)
if command -v emulator &>/dev/null; then
    echo "  [OK] emulator available"
    ((PASS++))
else
    echo "  [INFO] emulator not in PATH — install system-images via sdkmanager"
fi

echo ""
echo "=== Results: $PASS passed, $FAIL failed ==="

if [ "$FAIL" -gt 0 ]; then
    echo ""
    echo "Run 'bash scripts/android-setup.sh' to fix missing components."
    exit 1
else
    echo ""
    echo "Everything looks good! You're ready to build Android apps."
fi
