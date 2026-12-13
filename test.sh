#!/bin/bash
set -eu
cd "$(dirname "$0")"
export DEVELOPER_DIR=/Library/Developer/CommandLineTools
shasum -a 256 -c model.sha256
lib=$(echo .venv/lib/python*/site-packages/sherpa_onnx/lib)
swiftc Reading.swift Pinyin.swift Tests.swift -o reading-test
./reading-test
swiftc -import-objc-header Bridge.h AudioTest.swift Voice.swift Reading.swift Pinyin.swift -L "$lib" -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker "$PWD/$lib" -o audio-test
mkdir -p samples
for word in 今天又是新的一天 我要起床迎接清晨 今天是新的一天 今天又是美好的一天; do say -v Tingting -o "samples/$word.aiff" "$word"; done
./audio-test samples/*.aiff
mkdir -p weatherSamples
for word in 今天的天气是晴天 今天的天气是阵雨 最低气温零下五度 最低气温十度 最高气温十三度; do say -v Tingting -o "weatherSamples/$word.aiff" "$word"; done
swiftc -import-objc-header Bridge.h WeatherAudio.swift Voice.swift Reading.swift Pinyin.swift Weather.swift -L "$lib" -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker "$PWD/$lib" -o weatherSamples/probe
weatherSamples/probe
if [[ "${1:-}" == "--online" ]]; then
    swiftc Weather.swift WeatherTests.swift Reading.swift Pinyin.swift -o weather-test
    ./weather-test
fi
swiftc Alarm.swift Weather.swift Reading.swift Pinyin.swift TimeoutTest.swift -o weatherSamples/timeout-test
weatherSamples/timeout-test
