#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# PVNetwork — host project bootstrap for the universal Flutter client.
#
# Creates (or refreshes) the Flutter host projects inside universal/ (or a
# CI-provided target directory), applies the Android patches that wire the
# first-party pvxray core (MethodChannel plugin + VpnService), and installs
# the AAR artifact when it is available.
#
# Usage:
#   scripts/setup_host_projects.sh [platforms]          # local dev
#   TARGET=buildhost scripts/setup_host_projects.sh android   # CI override
#   PLATFORMS defaults to "android"; local devs may pass e.g. "android,windows,linux,macos,ios"
# ---------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PLATFORMS="${1:-android}"
TARGET_DIR="${TARGET:-$ROOT/universal}"
PATCHES="$ROOT/universal/patches/android"
KT_DIR="$TARGET_DIR/android/app/src/main/kotlin/com/pvnetwork/vpn"

command -v flutter >/dev/null 2>&1 || { echo "flutter is not on PATH" >&2; exit 1; }

mkdir -p "$TARGET_DIR"
echo "[pv] Creating host projects ($PLATFORMS) in $TARGET_DIR"
(cd "$TARGET_DIR" && flutter create --org com.pvnetwork --project-name vpn --platforms="$PLATFORMS" .)

# flutter create drops a default test/widget_test.dart referencing MyApp; the
# PVNetwork test suite replaces it.
rm -f "$TARGET_DIR/test/widget_test.dart"

if [[ -d "$PATCHES" ]]; then
  echo "[pv] Applying Android patches"
  mkdir -p "$KT_DIR"
  cp "$PATCHES/MainActivity.kt" "$PATCHES/PvxrayBridge.kt" "$PATCHES/PvxrayPlugin.kt" "$PATCHES/PVVpnService.kt" "$PATCHES/PVIkev2.kt" "$KT_DIR/"
  # The test class belongs ONLY in Android's androidTest source set; release
  # APKs never contain or expose an instrumentation entry point.
  ANDROID_TEST_DIR="$TARGET_DIR/android/app/src/androidTest/kotlin/com/pvnetwork/vpn"
  mkdir -p "$ANDROID_TEST_DIR"
  cp "$PATCHES/PVVpnLifecycleTest.kt" "$ANDROID_TEST_DIR/"
  GRADLE_TEST_FILE="$TARGET_DIR/android/app/build.gradle.kts"
  python3 - "$GRADLE_TEST_FILE" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
if 'useLegacyPackaging = true' not in s:
    assert 'android {' in s
    s=s.replace('android {', 'android {\n    packaging { jniLibs { useLegacyPackaging = true } }', 1)
s=s.replace('ndkVersion = flutter.ndkVersion', 'ndkVersion = "29.0.14206865"')
line='testInstrumentationRunner = "androidx.test.runner.AndroidJUnitRunner"'
if line not in s:
    anchor="defaultConfig {"
    assert anchor in s, "generated Android Gradle defaultConfig missing"
    s=s.replace(anchor,anchor+"\n        "+line,1)
deps='''

dependencies {
    androidTestImplementation("androidx.test:runner:1.6.2")
    androidTestImplementation("androidx.test.ext:junit:1.2.1")
}
'''
if 'androidx.test.ext:junit:' not in s:
    s += deps
open(p,'w').write(s)
PY

  MANIFEST="$TARGET_DIR/android/app/src/main/AndroidManifest.xml"
  RES="$TARGET_DIR/android/app/src/main/res"
  mkdir -p "$RES/drawable-nodpi" "$RES/mipmap-anydpi-v26" "$RES/mipmap-nodpi"
  cp "$ROOT/universal/lib/assets/brand/pvnetwork.jpg" "$RES/drawable-nodpi/pv_original.jpg"
  cp "$ROOT/universal/lib/assets/brand/pvnetwork.jpg" "$RES/mipmap-nodpi/ic_pv_launcher.jpg"
  cp "$PATCHES/ic_pv_launcher.xml" "$RES/mipmap-anydpi-v26/ic_pv_launcher.xml"
  if [[ -f "$MANIFEST" ]] && ! grep -q "PVVpnService" "$MANIFEST"; then
    python3 - "$MANIFEST" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace('@mipmap/ic_launcher', '@mipmap/ic_pv_launcher').replace('@drawable/ic_pv_logo', '@mipmap/ic_pv_launcher')
if 'android.hardware.camera' not in text:
    text = text.replace('</manifest>', '    <uses-feature android:name="android.hardware.camera" android:required="false" />\n    <uses-feature android:name="android.hardware.camera.autofocus" android:required="false" />\n    </manifest>')
text = text.replace('android:label="vpn"', 'android:label="PVNetwork"')
if 'android:allowBackup' not in text:
    text = text.replace('<application', '<application android:allowBackup="false"', 1)
service = '''        <service
            android:name=".PVVpnService"
            android:exported="false"
            android:foregroundServiceType="systemExempted"
            android:permission="android.permission.BIND_VPN_SERVICE">
            <intent-filter>
                <action android:name="android.net.VpnService" />
            </intent-filter>
        </service>
'''
assert '</application>' in text, 'unexpected AndroidManifest layout'
text = text.replace('</application>', service + '    </application>', 1)
permissions = [
    'android.permission.FOREGROUND_SERVICE',
    'android.permission.FOREGROUND_SERVICE_SYSTEM_EXEMPTED',
    'android.permission.POST_NOTIFICATIONS',
    'android.permission.INTERNET',
    'android.permission.CAMERA',
]
missing = [p for p in permissions if f'android:name="{p}"' not in text]
if missing:
    insert = ''.join(f'    <uses-permission android:name="{p}" />\n' for p in missing)
    assert '</manifest>' in text
    text = text.replace('</manifest>', insert + '</manifest>', 1)
open(path, 'w').write(text)
print('[pv] PVVpnService registered in AndroidManifest (FGS type + permissions)')
PY
  fi
fi

# Install the core AAR when a built artifact is present (CI or local gomobile bind).
AAR="$ROOT/core/xray-mobile/dist/pvxray.aar"
if [[ -f "$AAR" ]]; then
  echo "[pv] Installing pvxray.aar"
  mkdir -p "$TARGET_DIR/android/app/libs"
  cp "$AAR" "$TARGET_DIR/android/app/libs/pvxray.aar"
  GRADLE_FILE="$TARGET_DIR/android/app/build.gradle.kts"
  if [[ -f "$GRADLE_FILE" ]] && ! grep -q "libs/pvxray.aar" "$GRADLE_FILE"; then
    python3 - "$GRADLE_FILE" <<'PY'
import re
import sys
path = sys.argv[1]
text = open(path).read()
block = '\n    implementation(files("libs/pvxray.aar"))'
m = re.search(r'\bdependencies\s*\{', text)
if m:
    text = text[:m.end()] + block + text[m.end():]
    print('[pv] pvxray.aar injected into existing dependencies block')
else:
    text += '\ndependencies {\n    implementation(files("libs/pvxray.aar"))\n}\n'
    print('[pv] pvxray.aar appended as a new dependencies block')
open(path, 'w').write(text)
PY
  fi
else
  echo "[pv] ERROR: mandatory pvxray.aar is missing for Android." >&2
  echo "     Build the native core from this checkout before generating the host." >&2
  exit 1
fi

echo "[pv] flutter pub get"
(cd "$TARGET_DIR" && flutter pub get)

echo "[pv] Host project ready: $TARGET_DIR"
