#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
case "${1:-}" in
    '') set -- --notebook ;;
    --model) set -- ;;
    --editor|--literary) set -- "$1" ;;
    *) echo 'Usage: ./test.sh [--editor|--literary|--model]' >&2; exit 2 ;;
esac
cmp Sources/Pillow/PillowVoice.swift DictationLab/Sources/Lab/PillowVoice.swift
./build.sh
result=$(build.noindex/Pillow.app/Contents/MacOS/Pillow --smoke "$@")
printf '%s\n' "$result"
[[ "$result" == PASS\ * ]]
