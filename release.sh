#!/bin/bash
set -eu
cd "$(dirname "$0")"
./build.sh
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
mkdir -p dist
archive="nwakeup-v${version}-macOS-arm64.zip"
ditto -c -k --norsrc --keepParent nwakeup.app "dist/$archive"
cd dist
shasum -a 256 "$archive" > "$archive.sha256"
