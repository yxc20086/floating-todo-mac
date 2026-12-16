#!/bin/bash
set -eu
cd "$(dirname "$0")"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
swiftc Sources/ListStore.swift Tests/main.swift -o "$T/model"
"$T/model"
swiftc Sources/[A-Z]*.swift Tests/Window/main.swift -o "$T/window"
"$T/window" "$@"
