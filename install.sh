#!/usr/bin/env bash

set -euo pipefail

readonly APP_ID="t3-code"
readonly ICON_URL="https://raw.githubusercontent.com/pingdotgg/t3code/main/assets/prod/black-universal-1024.png"
readonly DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
readonly INSTALL_DIR="$HOME/.local/opt/$APP_ID"
readonly INSTALLED_APPIMAGE="$INSTALL_DIR/T3-Code.AppImage"
readonly ICON_FILE="$DATA_HOME/icons/$APP_ID.png"
readonly DESKTOP_FILE="$DATA_HOME/applications/$APP_ID.desktop"
readonly LAUNCHER_FILE="$HOME/.local/bin/$APP_ID-launcher"
readonly LEGACY_ICON="$DATA_HOME/icons/hicolor/1024x1024/apps/$APP_ID.png"

usage() {
    cat <<'EOF'
Usage: install.sh [--appimage FILE] [--icon PNG]
       install.sh FILE [--icon PNG]
       install.sh --uninstall

Install a T3 Code AppImage for the current user. Without an AppImage argument,
the script opens a file chooser or searches common download locations.
EOF
}

refresh_desktop_cache() {
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 || true
    fi
}

uninstall_app() {
    rm -f -- \
        "$DESKTOP_FILE" \
        "$ICON_FILE" \
        "$LEGACY_ICON" \
        "$LAUNCHER_FILE" \
        "$INSTALLED_APPIMAGE"
    rmdir -- "$INSTALL_DIR" 2>/dev/null || true
    refresh_desktop_cache
    printf 'Removed T3 Code and its desktop entry.\n'
}

find_appimages() {
    local -a matches=()

    shopt -s nullglob
    matches=(
        "$HOME"/Applications/T3-Code-*.AppImage
        "$HOME"/applications/T3-Code-*.AppImage
        "$HOME"/Downloads/T3-Code-*.AppImage
        "$HOME"/Downloads/t3-code*.AppImage
    )
    shopt -u nullglob
    printf '%s\n' "${matches[@]}"
}

choose_appimage() {
    local choice index
    local -a matches=()

    if command -v zenity >/dev/null 2>&1 && [[ -n "${DISPLAY-}${WAYLAND_DISPLAY-}" ]]; then
        zenity --file-selection \
            --title="Choose the T3 Code AppImage" \
            --file-filter="AppImage files | *.AppImage"
        return
    fi

    mapfile -t matches < <(find_appimages)
    if ((${#matches[@]} == 1)); then
        printf '%s\n' "${matches[0]}"
        return
    fi
    if ((${#matches[@]} == 0 || ! -t 0)); then
        return 1
    fi

    printf 'Choose the T3 Code AppImage:\n' >&2
    for index in "${!matches[@]}"; do
        printf '  %d) %s\n' "$((index + 1))" "${matches[index]}" >&2
    done
    printf 'Selection: ' >&2
    read -r choice
    if [[ ! "$choice" =~ ^[0-9]+$ ]] || ((choice < 1 || choice > ${#matches[@]})); then
        return 1
    fi
    printf '%s\n' "${matches[choice - 1]}"
}

assert_elf() {
    local path="$1"
    if [[ "$(od -An -tx1 -N4 "$path" | tr -d ' \n')" != "7f454c46" ]]; then
        printf 'The selected AppImage is not an ELF executable: %s\n' "$path" >&2
        exit 1
    fi
}

assert_png() {
    local path="$1"
    if [[ "$(od -An -tx1 -N8 "$path" | tr -d ' \n')" != "89504e470d0a1a0a" ]]; then
        printf 'The selected icon is not a PNG file: %s\n' "$path" >&2
        exit 1
    fi
}

appimage=""
icon_source=""

while (($#)); do
    case "$1" in
        --appimage)
            [[ $# -ge 2 ]] || { printf '%s\n' '--appimage needs a file path.' >&2; exit 2; }
            appimage="$2"
            shift 2
            ;;
        --icon)
            [[ $# -ge 2 ]] || { printf '%s\n' '--icon needs a PNG file path.' >&2; exit 2; }
            icon_source="$2"
            shift 2
            ;;
        --uninstall)
            uninstall_app
            exit 0
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        --*)
            printf 'Unknown option: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
        *)
            [[ -z "$appimage" ]] || { printf 'Only one AppImage may be selected.\n' >&2; exit 2; }
            appimage="$1"
            shift
            ;;
    esac
done

if [[ -z "$appimage" ]]; then
    appimage="$(choose_appimage || true)"
fi
if [[ -z "$appimage" ]]; then
    printf 'No AppImage selected.\n' >&2
    exit 1
fi
if [[ ! -f "$appimage" ]]; then
    printf 'AppImage does not exist: %s\n' "$appimage" >&2
    exit 1
fi

appimage="$(realpath "$appimage")"
assert_elf "$appimage"

if [[ -n "$icon_source" ]]; then
    if [[ ! -f "$icon_source" ]]; then
        printf 'Icon does not exist: %s\n' "$icon_source" >&2
        exit 1
    fi
    icon_source="$(realpath "$icon_source")"
    assert_png "$icon_source"
fi

mkdir -p -- \
    "$INSTALL_DIR" \
    "$(dirname "$ICON_FILE")" \
    "$(dirname "$DESKTOP_FILE")" \
    "$(dirname "$LAUNCHER_FILE")"

temp_appimage="$(mktemp "$INSTALL_DIR/T3-Code.AppImage.XXXXXX")"
temp_icon="$(mktemp "$DATA_HOME/icons/$APP_ID.png.XXXXXX")"
trap 'rm -f -- "$temp_appimage" "$temp_icon"' EXIT

install -m 0755 "$appimage" "$temp_appimage"
if [[ -n "$icon_source" ]]; then
    install -m 0644 "$icon_source" "$temp_icon"
elif command -v curl >/dev/null 2>&1; then
    curl --fail --location --silent --show-error "$ICON_URL" --output "$temp_icon"
elif command -v wget >/dev/null 2>&1; then
    wget --quiet --output-document="$temp_icon" "$ICON_URL"
else
    printf 'Install curl or wget, or select an icon with --icon.\n' >&2
    exit 1
fi
assert_png "$temp_icon"

mv -f -- "$temp_appimage" "$INSTALLED_APPIMAGE"
mv -f -- "$temp_icon" "$ICON_FILE"
rm -f -- "$LEGACY_ICON"

printf '#!/usr/bin/env bash\nexec %q "$@"\n' "$INSTALLED_APPIMAGE" >"$LAUNCHER_FILE"
chmod 0755 "$LAUNCHER_FILE"

cat >"$DESKTOP_FILE" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=T3 Code
Comment=Control local coding agents
Exec=${LAUNCHER_FILE} %U
Icon=${ICON_FILE}
Terminal=false
Categories=Development;IDE;
StartupNotify=true
StartupWMClass=t3code
MimeType=x-scheme-handler/t3code;
EOF
chmod 0644 "$DESKTOP_FILE"

if command -v desktop-file-validate >/dev/null 2>&1; then
    desktop-file-validate "$DESKTOP_FILE"
fi
refresh_desktop_cache

printf 'Installed T3 Code at %s\n' "$INSTALLED_APPIMAGE"
printf 'Created desktop entry at %s\n' "$DESKTOP_FILE"
