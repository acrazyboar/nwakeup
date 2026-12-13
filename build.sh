#!/bin/bash
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
shasum -a 256 -c model.sha256
lib=$(echo .venv/lib/python*/site-packages/sherpa_onnx/lib)
app="nwakeup.app"
root="$app/Contents"
mkdir -p "$root"/{Resources,MacOS,Frameworks}
mkdir -p "$root/Resources/Pinyin"
cp Pinyin/{*.json,LICENSE.txt} "$root/Resources/Pinyin/"
mkdir -p "$root/Resources/Licenses"
cp Licenses/* "$root/Resources/Licenses/"
cp Info.plist "$root/"
cp model/{model.int8.onnx,tokens.txt} "$root/Resources/"
cp "$lib"/{libsherpa-onnx-c-api,libonnxruntime.1.24.4}.dylib "$root/Frameworks/"
swiftc -target arm64-apple-macosx26.0 -O -import-objc-header Bridge.h App.swift Weather.swift Alarm.swift Reading.swift Pinyin.swift Voice.swift -L "$root/Frameworks" -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' -o "$root/MacOS/nwakeup"
codesign --force --deep --sign - "$app"
codesign --verify --deep --strict "$app"
