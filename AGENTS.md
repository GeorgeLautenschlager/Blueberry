# Blueberry — Android Build Guide

This file teaches you (the coding agent) how to build, test, and manage Android apps.
Everything needed is documented here so neither of us has to hold the Android toolchain in our heads again.

---

## Quick Reference

| Task | Command |
|------|---------|
| Setup toolchain | `bash scripts/android-setup.sh` |
| Check status | `bash scripts/android-check.sh` |
| Build debug APK | `bash scripts/android-build.sh apk` |
| Build release APK | `bash scripts/android-build.sh apk-release` |
| Build AAB (Play Store) | `bash scripts/android-build.sh aab` |
| Run unit tests | `bash scripts/android-test.sh unit` |
| Run instrumented tests | `bash scripts/android-test.sh instrumented` |
| Full CI run | `bash scripts/android-ci.sh` |

---

## 1. Environment Setup

### Prerequisites (already on this machine)

- **Java 17** — OpenJDK is installed at `/usr/lib/jvm/java-17-openjdk-amd64`
- **Node.js / npm** — for tooling if needed
- **git** — version control

### Android SDK Setup

Run the setup script to install the Android SDK command-line tools:

```bash
bash scripts/android-setup.sh
```

This will:
1. Download and extract the Android Command Line Tools
2. Set `ANDROID_HOME` / `ANDROID_SDK_ROOT` in your shell profile
3. Accept all SDK licenses
4. Install required SDK packages (platform-tools, build-tools, platform)

### Verify Installation

```bash
source ~/.bashrc  # or restart terminal
bash scripts/android-check.sh
```

Expected output:
- Java version ≥ 17 ✓
- Android SDK root set ✓
- `adb` available ✓
- Required SDK packages installed ✓

---

## 2. Project Structure (Standard Android)

When working on an Android project, expect this structure:

```
project-root/
├── app/                    # Main application module
│   ├── build.gradle.kts    # Module-level Gradle config
│   └── src/
│       ├── main/
│       │   ├── AndroidManifest.xml
│       │   ├── java/       # Kotlin/Java source
│       │   └── res/        # Resources (layouts, strings, etc.)
│       ├── test/           # Unit tests
│       └── androidTest/    # Instrumented tests
├── build.gradle.kts        # Project-level Gradle config
├── settings.gradle.kts     # Module settings
├── gradlew                 # Gradle wrapper (Linux)
├── gradlew.bat             # Gradle wrapper (Windows)
└── gradle/
    └── wrapper/            # Wrapper JAR and properties
```

If the project uses `build.gradle` (Groovy) instead of `.kts`, that's fine — adapt accordingly.

---

## 3. Building

### Build Debug APK

```bash
cd <project-root>
./gradlew assembleDebug
# or via helper:
bash scripts/android-build.sh apk
```

Output: `app/build/outputs/apk/debug/app-debug.apk`

### Build Release APK (unsigned)

```bash
./gradlew assembleRelease
```

### Build AAB (Android App Bundle — for Play Store)

```bash
./gradlew bundleRelease
```

Output: `app/build/outputs/bundle/release/app-release.aab`

### Gradle Wrapper

Always prefer the wrapper (`./gradlew`) over a system-installed `gradle`. It ensures consistent versions. If the wrapper is missing, generate it:

```bash
# From within an Android project with build.gradle present:
gradle wrapper  # if gradle is installed
# or manually create:
mkdir -p gradle/wrapper
echo 'distributionUrl=https\://services.gradle.org/distributions/gradle-8.9-bin.zip' > gradle/wrapper/gradle-wrapper.properties
curl -L -o gradle/wrapper/gradle-wrapper.jar https://github.com/gradle/gradle/raw/v8.9.0/gradle/wrapper/gradle-wrapper.jar
chmod +x gradlew
```

---

## 4. Testing

### Unit Tests (JVM)

Run fast unit tests that don't need an Android device/emulator:

```bash
./gradlew test
# or via helper:
bash scripts/android-test.sh unit
```

### Instrumented Tests (Android Device/Emulator)

These require a running emulator or physical device:

```bash
# Start an emulator (headless, for CI):
emulator -avd Pixel_6_API_34 -no-audio -no-window &

# Wait for it to boot:
adb wait-for-device shell 'getprop sys.boot_completed' && adb shell input keyevent 82

# Run tests:
./gradlew connectedAndroidTest
# or via helper:
bash scripts/android-test.sh instrumented
```

### Test with Local Emulator (Headless)

For CI / headless environments, use a virtual device:

```bash
# Create AVD if it doesn't exist:
avdmanager create avd -n Pixel_6_API_34 -k "system-images;android-34;default;x86_64" --force

# Run with emulator:
emulator -avd Pixel_6_API_34 -no-audio -no-window -gpu swiftshader_indirect &
```

---

## 5. Debugging Common Issues

### "SDK not found" / `ANDROID_HOME` not set

```bash
export ANDROID_HOME=$HOME/Android/Sdk
export PATH=$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin
# Add to ~/.bashrc for persistence:
echo 'export ANDROID_HOME=$HOME/Android/Sdk' >> ~/.bashrc
echo 'export PATH=$PATH:$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin' >> ~/.bashrc
```

### Gradle build fails with Java version mismatch

Ensure `JAVA_HOME` points to JDK 17+:

```bash
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
echo 'export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64' >> ~/.bashrc
```

### Emulator won't start — "HAXM not installed" or virtualization issues

On Linux, KVM should work. Verify:

```bash
ls /dev/kvm  # should exist
sudo apt install qemu-kvm libvirt-daemon-system libvirt-clients bridge-utils
```

If no hardware acceleration, the emulator will be slow but still functional (just slower).

### "Gradle sync failed" — dependency resolution errors

Common fixes:
1. `./gradlew --refresh-dependencies`
2. Check internet connectivity (Gradle downloads from Maven Central / Google)
3. Verify `repositories { google() mavenCentral() }` in build.gradle
4. Invalidate caches: `rm -rf ~/.gradle/caches/ && ./gradlew clean`

### ProGuard / R8 shrinking errors for release builds

Add keep rules to `proguard-rules.pro`:
```proguard
-keep class com.yourpackage.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**
```

---

## 6. Signing & Release

### Generate a Keystore (one-time)

```bash
keytool -genkeypair -v \
  -storetype PKCS12 \
  -keystore my-release-key.jks \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -alias release-alias \
  -storepass YOUR_PASSWORD \
  -keypass YOUR_PASSWORD \
  -dname "CN=Your Name, OU=Org, O=Company, L=City, ST=State, C=US"
```

### Configure signing in `app/build.gradle.kts`

```kotlin
android {
    signingConfigs {
        create("release") {
            storeFile = file("../my-release-key.jks")
            storePassword = System.getenv("KEYSTORE_PASSWORD") ?: ""
            keyAlias = "release-alias"
            keyPassword = System.getenv("KEY_PASSWORD") ?: ""
        }
    }
    buildTypes {
        release {
            signingConfig = signingConfigs.getByName("release")
            isMinifyEnabled = true
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
        }
    }
}
```

### Build signed release APK

```bash
./gradlew assembleRelease
# or with env vars:
KEYSTORE_PASSWORD=xxx KEY_PASSWORD=xxx ./gradlew assembleRelease
```

---

## 7. CI / Automation Tips

For headless CI environments (GitHub Actions, etc.):

1. Use `actions/setup-java@v4` for Java
2. Use `android-actions/setup-android@v2` or manually install SDK via cmdline-tools
3. Create a headless emulator with `avdmanager`
4. Run `./gradlew assembleDebug test` as the main check
5. Only run instrumented tests if an emulator is available

---

## 8. Helper Scripts Reference

All helper scripts are in `scripts/`. They handle common tasks so you don't need to remember exact Gradle flags or SDK paths.

### `android-setup.sh`
Installs the Android SDK cmdline-tools and configures environment variables.

### `android-check.sh`
Verifies that Java, Android SDK, adb, and required packages are all available.

### `android-build.sh [target]`
Builds the app. Targets: `apk` (debug), `apk-release`, `aab`. Defaults to `apk`.

### `android-test.sh [type]`
Runs tests. Types: `unit`, `instrumented`. Defaults to `unit`.

### `android-ci.sh`
Full CI pipeline: setup → build debug → run unit tests → report results.

---

## 9. When You See an Android Project

1. **First**, check if the project already has a Gradle wrapper (`./gradlew`). If yes, skip setup and go straight to building.
2. **If no wrapper**, generate one (see section 3).
3. **Check `app/build.gradle.kts`** for dependencies, minSdk/targetSdk, and signing config.
4. **Build debug first**: `./gradlew assembleDebug` — this is the fastest way to verify everything works.
5. **Run unit tests**: `./gradlew test` — fast feedback loop.
6. **Only then** consider release builds or instrumented tests.

---

## 10. Notes for This Repository (Blueberry)

This repo (`GeorgeLautenschlager/Blueberry`) is a pi-coding-agent project with an orchestrator extension for GitHub issue management. It does not currently contain an Android app — this AGENTS.md exists so that when we *do* work on Android projects, the agent knows exactly what to do without needing human guidance on the toolchain.

The helper scripts in `scripts/` are designed to be copied into any Android project and adapted as needed. They're intentionally minimal: they document the workflow rather than abstract it away.
