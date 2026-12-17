#!/bin/bash
# Runs Swift Testing tests without SwiftPM.
set -euo pipefail
cd "$(dirname "$0")/.."
dev=$(xcode-select -p)
frameworks="$dev/Library/Developer/Frameworks"
mkdir -p build/test
cat >build/test/main.swift <<'M'
import Testing
await Testing.__swiftPMEntryPoint() as Never
M
swiftc -swift-version 6 -target "$(uname -m)-apple-macosx14.0" -enable-testing -parse-as-library -static -emit-library -emit-module \
	-module-name VNPCore -emit-module-path build/test/VNPCore.swiftmodule -o build/test/libVNPCore.a Sources/VNPCore/*.swift
swiftc -swift-version 6 -target "$(uname -m)-apple-macosx14.0" -module-name VNPCoreTests \
	-I build/test -L build/test -lVNPCore -F "$frameworks" -framework Testing \
	-plugin-path "$dev/usr/lib/swift/host/plugins/testing" \
	-Xlinker -rpath -Xlinker "$frameworks" -Xlinker -rpath -Xlinker "$dev/Library/Developer/usr/lib" \
	-o build/test/run Tests/VNPCoreTests/*.swift build/test/main.swift
build/test/run
