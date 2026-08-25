#!/usr/bin/env bash

set -euo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

if ! command -v zenity >/dev/null 2>&1; then
    printf 'This interface needs Zenity. Run install.sh directly instead.\n' >&2
    exit 1
fi

appimage="$(zenity --file-selection \
    --title="Choose the T3 Code AppImage" \
    --file-filter="AppImage files | *.AppImage")" || exit 0

icon_args=()
if zenity --question \
    --title="T3 Code installer" \
    --text="Use your own icon?" \
    --ok-label="Choose icon" \
    --cancel-label="Use official icon"; then
    icon="$(zenity --file-selection \
        --title="Choose a PNG icon" \
        --file-filter="PNG images | *.png")" || exit 0
    icon_args=(--icon "$icon")
fi

if ! zenity --question \
    --title="Ready to install" \
    --no-markup \
    --text="T3 Code\n\nAppImage: $(basename -- "$appimage")\nIcon: $([[ ${#icon_args[@]} -gt 0 ]] && basename -- "${icon_args[1]}" || printf 'Official T3 Code icon')\n\nInstall for the current user?" \
    --ok-label="Install" \
    --cancel-label="Cancel"; then
    exit 0
fi

log_file="$(mktemp)"
trap 'rm -f -- "$log_file"' EXIT

if "$SCRIPT_DIR/install.sh" --appimage "$appimage" "${icon_args[@]}" >"$log_file" 2>&1; then
    zenity --info \
        --title="T3 Code installed" \
        --text="T3 Code is ready in your application menu." \
        --ok-label="Done"
else
    zenity --error \
        --title="Installation failed" \
        --no-markup \
        --text="$(sed -n '1,12p' "$log_file")"
    exit 1
fi
