#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

work=$(mktemp -d)
trap 'rm -r "$work"' EXIT
mkdir "$work/AppIcon.iconset"

swiftc -parse-as-library -swift-version 6 -o "$work/make-icon" \
  Sources/MosslabApp/Theme.swift Sources/MosslabApp/MossView.swift scripts/make-icon.swift
"$work/make-icon" "$work/AppIcon.iconset"
iconutil --convert icns --output Resources/AppIcon.icns "$work/AppIcon.iconset"
