#!/bin/bash
# Builds build/VNP.app with swiftc from Command Line Tools: no Xcode, no SwiftPM.
set -euo pipefail
cd "$(dirname "$0")/.."
target="$(uname -m)-apple-macosx14.0"
app=build/VNP.app
mkdir -p build/lib "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O -swift-version 6 -target "$target" -parse-as-library -static -emit-library -emit-module \
	-module-name VNPCore -emit-module-path build/lib/VNPCore.swiftmodule -o build/lib/libVNPCore.a Sources/VNPCore/*.swift
swiftc -O -swift-version 6 -target "$target" -parse-as-library -module-name VNP \
	-I build/lib -L build/lib -lVNPCore -o "$app/Contents/MacOS/VNP" Sources/VNP/*.swift
mkdir -p build/VNP.iconset
swiftc -swift-version 6 -target "$target" -parse-as-library -o build/lib/icon Sources/VNP/Logo.swift scripts/icon.swift
build/lib/icon build/VNP.iconset
iconutil -c icns build/VNP.iconset -o "$app/Contents/Resources/VNP.icns"
cp Resources/Info.plist "$app/Contents/Info.plist"

# Root helper with its own copies of the WireGuard tools. Homebrew's files are writable by any
# program of this user, so they must not be what runs as root without a password.
helper="$app/Contents/Resources/helper"
brew=$(brew --prefix)
mkdir -p "$helper/lib"
swiftc -O -swift-version 6 -target "$target" -module-name VNPHelper -o "$helper/vnp-helper" \
	Sources/VNPCore/TunnelConfig.swift Sources/VNPCore/TunnelStore.swift Sources/VNPCore/SystemDNS.swift Sources/VNPHelper/main.swift
cp Resources/install.sh "$app/Contents/Resources/install.sh"
cp Resources/helper.sh "$helper/helper.sh"
cp Resources/helper-version "$helper/version"
for tool in bash wg wg-quick wireguard-go; do install -m 755 "$brew/bin/$tool" "$helper/$tool"; done
for lib in readline/lib/libreadline.8 readline/lib/libhistory.8 ncurses/lib/libncursesw.6 gettext/lib/libintl.8; do
	name=$(basename "$lib").dylib
	install -m 755 "$brew/opt/$lib.dylib" "$helper/lib/$name"
	install_name_tool -id "@loader_path/$name" "$helper/lib/$name" 2>/dev/null
	install_name_tool -change "$brew/opt/$lib.dylib" "@loader_path/lib/$name" "$helper/bash" 2>/dev/null
done
for file in "$helper"/lib/*.dylib "$helper"/{bash,wg,wireguard-go,vnp-helper}; do codesign --force --sign - "$file" 2>/dev/null; done
if otool -L "$helper"/lib/*.dylib "$helper"/{bash,wg,wireguard-go,vnp-helper} | grep "^	$brew"; then
	echo "A bundled tool still depends on Homebrew." >&2
	exit 1
fi
codesign --force --sign - "$app"
echo "Built: $app"

# --install: copy to /Applications, from where it can open at login.
if [[ ${1:-} == --install ]]; then
	ditto "$app" /Applications/VNP.app
	touch /Applications/VNP.app
	register=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
	"$register" -u "$PWD/$app" || true
	"$register" -f /Applications/VNP.app
	echo "Installed: /Applications/VNP.app"
fi
