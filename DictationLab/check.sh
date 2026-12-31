#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
swift run -c release BenchTests
binary='dist/Pillow Dictation Lab.app/Contents/MacOS/Lab'
"$binary" --check-lab
for page in setup engines review scores; do
    "$binary" --check-lab --snapshot "--$page" > ".lab/$page.png"
    file ".lab/$page.png" | grep 'PNG image'
done
python3 -B Setup/assets.py
swift Setup/Apple.swift
