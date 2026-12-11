#!/usr/bin/env bash
# Run from the source directory so Quickshell can reload edited production
# widgets. A separate entrypoint and shell ID keep production services off.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
shell="$(cd "$here/../.." && pwd)"
exec quickshell -p "$shell/workbench.qml"
