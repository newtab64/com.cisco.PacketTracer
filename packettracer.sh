#!/usr/bin/env bash
set -euo pipefail

app_root="${PT_APP_ROOT:-/app}"
if [ -n "${FLATPAK_ID:-}" ] && [ -n "${XDG_DATA_HOME:-}" ]; then
  export HOME="${XDG_DATA_HOME}/home"
  mkdir -p "$HOME"
fi

export PT9HOME="${app_root}/opt/pt"
export LD_LIBRARY_PATH="${app_root}/opt/pt/bin:${app_root}/usr/lib${LD_LIBRARY_PATH:+:${LD_LIBRARY_PATH}}"
export QT_QPA_PLATFORM=xcb
export QT_QUICK_BACKEND=auto
# shortcut: disables Chromium's nested userns sandbox inside bubblewrap, remove if PT switches to system QtWebEngine/zypak
export QTWEBENGINE_DISABLE_SANDBOX=1

cd "${app_root}/opt/pt/bin"
exec ./PacketTracer "$@"
