#!/usr/bin/env bash
set -euo pipefail

readonly SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
command -v zenity >/dev/null 2>&1 || { printf 'The graphical installer needs Zenity.\n' >&2; exit 1; }

appimage="$(zenity --file-selection --title="Choose an AppImage" \
    --file-filter="AppImage files | *.AppImage")" || exit 0
filename="$(basename -- "$appimage")"
suggested_name="${filename%.AppImage}"
suggested_name="${suggested_name%.appimage}"
suggested_name="${suggested_name//_/ }"
app_name="$(zenity --entry --title="Name the application" \
    --text="This name will appear in your application menu." \
    --entry-text="$suggested_name")" || exit 0
[[ -n "$app_name" ]] || { zenity --error --title="Name required" --text="Enter an application name."; exit 1; }

icon_args=()
if zenity --question --title="Application icon" \
    --text="Choose your own PNG or SVG icon?" \
    --ok-label="Choose icon" --cancel-label="Use built-in icon"; then
    icon="$(zenity --file-selection --title="Choose an icon" \
        --file-filter="Icon files | *.png *.svg")" || exit 0
    icon_args=(--icon "$icon")
fi
icon_name="Built-in AppImage icon"
((${#icon_args[@]} == 0)) || icon_name="$(basename -- "${icon_args[1]}")"

zenity --question --title="Ready to install" --no-markup \
    --text="Application: $app_name\nAppImage: $filename\nIcon: $icon_name\n\nInstall for the current user?" \
    --ok-label="Install" --cancel-label="Cancel" || exit 0

log_file="$(mktemp)"
trap 'rm -f -- "$log_file"' EXIT
if "$SCRIPT_DIR/install.sh" --appimage "$appimage" --name "$app_name" \
    "${icon_args[@]}" >"$log_file" 2>&1; then
    zenity --info --title="Application installed" \
        --text="$app_name is ready in your application menu." --ok-label="Done"
else
    zenity --error --title="Installation failed" --no-markup \
        --text="$(sed -n '1,12p' "$log_file")"
    exit 1
fi
