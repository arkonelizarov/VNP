#!/bin/bash
# Builds VNP with Xcode. Needs Go, XcodeGen and Config/Local.xcconfig with your developer team.
# Usage: build.sh [--install] [--unsigned] | build.sh --test
set -euo pipefail
cd "$(dirname "$0")/.."
root=$PWD
mkdir -p build/engine build/VNP.iconset build/tools

# WireGuard's Go engine, built with the upstream Makefile (it patches a private copy of Go so that
# timers keep running while the Mac sleeps).
if [[ ! -f build/engine/libwg-go.a || Vendor/WireGuard/WireGuardKitGo/go.mod -nt build/engine/libwg-go.a ]]; then
	make -C Vendor/WireGuard/WireGuardKitGo ARCHS=arm64 DEPLOYMENT_TARGET_CLANG_FLAG_NAME=mmacosx-version-min \
		DEPLOYMENT_TARGET_CLANG_ENV_NAME=MACOSX_DEPLOYMENT_TARGET MACOSX_DEPLOYMENT_TARGET=14.0 \
		CONFIGURATION_BUILD_DIR="$root/build/engine" CONFIGURATION_TEMP_DIR="$root/build/engine-tmp"
fi

swiftc -swift-version 6 -parse-as-library -o build/tools/icon Sources/VNP/Logo.swift scripts/icon.swift
build/tools/icon build/VNP.iconset
iconutil -c icns build/VNP.iconset -o build/VNP.icns
xcodegen generate --quiet

if [[ ${1:-} == --test ]]; then
	exec xcodebuild test -quiet -project VNP.xcodeproj -scheme Tests -destination "platform=macOS,arch=arm64" -derivedDataPath build/xcode
fi

signing=(-allowProvisioningUpdates -allowProvisioningDeviceRegistration)
[[ " $* " != *" --unsigned "* ]] || signing=(CODE_SIGNING_ALLOWED=NO)
xcodebuild build -quiet -project VNP.xcodeproj -scheme VNP -configuration Release \
	-destination "platform=macOS,arch=arm64" -derivedDataPath build/xcode "${signing[@]}"
app=build/xcode/Build/Products/Release/VNP.app
echo "Built: $app"

if [[ " $* " == *" --install "* ]]; then
	ditto "$app" /Applications/VNP.app
	echo "Installed: /Applications/VNP.app"
fi
