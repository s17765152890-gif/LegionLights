#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
name="刃 · 机箱灯光.app"
target="${1:-$HOME/Applications}"
app="$build/$name"
bundleID="io.github.legionlights.mac"
if [[ -e "$target/$name" ]]; then
    # Keep existing settings when upgrading a local development build.
    installed="$target/$name/Contents/Info.plist"
    current="$(plutil -extract CFBundleIdentifier raw "$installed")"
    executable="$(plutil -extract CFBundleExecutable raw "$installed")"
    if [[ "$executable" != LegionLights ]] || [[ "$current" != "$bundleID" && ! "$current" =~ ^local\.[A-Za-z0-9_-]+\.LegionLights$ ]]; then
        echo "Unrecognized app at $target/$name. Choose a different directory." >&2
        exit 1
    fi
    bundleID="$current"
fi
mkdir -p "$app/Contents/"{MacOS,Resources} "$build/Icon.iconset" "$target"
xcrun swiftc Lights.swift Themes.swift Test.swift -o "$build/check"
"$build/check"
xcrun swiftc -O Lights.swift Themes.swift Panel.swift -o "$app/Contents/MacOS/LegionLights"
xcrun swiftc -parse-as-library Icon.swift -o "$build/draw-icon"
"$build/draw-icon" "$build/Icon.iconset"
iconutil -c icns "$build/Icon.iconset" -o "$app/Contents/Resources/Legion.icns"
install -m 0644 LICENSE "$app/Contents/Resources/LICENSE"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.legionlights.mac</string>
<key>CFBundleExecutable</key><string>LegionLights</string>
<key>CFBundleName</key><string>刃 · 机箱灯光</string>
<key>CFBundleDisplayName</key><string>刃 · 机箱灯光</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0.1</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundleIconFile</key><string>Legion.icns</string>
<key>NSHighResolutionCapable</key><true/>
<key>CFBundleDevelopmentRegion</key><string>zh_CN</string>
</dict></plist>
PLIST
plutil -replace CFBundleIdentifier -string "$bundleID" "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
if test -e "$target/$name"; then
    test "$(plutil -extract CFBundleIdentifier raw "$target/$name/Contents/Info.plist")" = "$bundleID"
    mv "$target/$name" "$target/LegionLights-$(date +%s).backup"
fi
ditto "$app" "$target/$name"
codesign --verify --strict "$target/$name"
