#!/usr/bin/env bash
# Separate shell instance; never starts the production ShellState.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
shell="$(cd "$here/../.." && pwd)"
scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
cp -R "$shell/." "$scratch/"
cp "$here/WorkbenchShell.qml.in" "$scratch/shell.qml"
quickshell -p "$scratch"
