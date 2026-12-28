#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app="$PWD/dist/OrbitClock.app"
mode="${1:-run}"
mkdir -p "$app/Contents/"{MacOS,Resources} .build/cache
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
export SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/cache"
if [[ "$mode" != "--build" ]];then pkill -f "^$app/Contents/MacOS/OrbitClock" || true;fi
configuration=release
flags=(-debug-info-format none)
if [[ "$mode" == "--debug" ]]; then
    configuration=debug
    flags=(-debug-info-format dwarf)
fi
swift build "${flags[@]}" -c "$configuration" --disable-sandbox --cache-path "$PWD/.build/cache" --config-path "$PWD/.build/config" --security-path "$PWD/.build/security"
cp ".build/$configuration/OrbitClock" "$app/Contents/MacOS/"
cp Missions.json "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIdentifier</key><string>local.orbitclock.simulator</string>
<key>CFBundleExecutable</key><string>OrbitClock</string>
<key>CFBundleName</key><string>OrbitClock</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
case "$mode" in
--build) exit 0;;
--debug) lldb -- "$app/Contents/MacOS/OrbitClock";exit;;
esac
/usr/bin/open -n "$app"
case "$mode" in
--verify) sleep 2;pgrep -x OrbitClock;;
--logs) /usr/bin/log stream --info --predicate 'process == "OrbitClock"';;
--telemetry) /usr/bin/log stream --info --predicate 'subsystem == "local.orbitclock.simulator"';;
esac
