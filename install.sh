#!/usr/bin/env bash
set -euo pipefail

readonly DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
readonly APPS_ROOT="$HOME/.local/opt/app-images"
readonly BIN_HOME="$HOME/.local/bin"
readonly DEFAULT_ICON="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/assets/app-image.svg"

usage() {
    cat <<'EOF'
Usage: install.sh --appimage FILE [--name NAME] [--icon PNG_OR_SVG]
       install.sh FILE [--name NAME] [--icon PNG_OR_SVG]
       install.sh --uninstall APP_ID
       install.sh --list
EOF
}

slugify() {
    local slug
    slug="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9._-]+/-/g; s/-+/-/g; s/^[.-]+//; s/[.-]+$//')"
    printf '%s\n' "${slug:-app}"
}

name_from_file() {
    local name="${1##*/}"
    name="${name%.AppImage}"
    name="${name%.appimage}"
    printf '%s\n' "${name//_/ }"
}

refresh_desktop_cache() {
    if command -v update-desktop-database >/dev/null 2>&1; then
        update-desktop-database "$DATA_HOME/applications" >/dev/null 2>&1 || true
    fi
}

assert_appimage() {
    [[ -f "$1" ]] || { printf 'AppImage does not exist: %s\n' "$1" >&2; exit 1; }
    if [[ "$(od -An -tx1 -N4 "$1" | tr -d ' \n')" != "7f454c46" ]]; then
        printf 'The selected file is not an ELF AppImage: %s\n' "$1" >&2
        exit 1
    fi
}

icon_type() {
    case "$(file --brief --mime-type -- "$1" 2>/dev/null || true)" in
        image/png) printf 'png\n' ;;
        image/svg+xml) printf 'svg\n' ;;
        *) printf 'The icon must be a PNG or SVG file: %s\n' "$1" >&2; return 1 ;;
    esac
}

list_apps() {
    local desktop id name found=false
    shopt -s nullglob
    for desktop in "$DATA_HOME"/applications/appimage-*.desktop; do
        found=true
        id="${desktop##*/appimage-}"
        id="${id%.desktop}"
        name="$(sed -n 's/^Name=//p' "$desktop" | head -n 1)"
        printf '%-24s %s\n' "$id" "$name"
    done
    shopt -u nullglob
    $found || printf 'No AppImages installed by this tool.\n'
}

uninstall_app() {
    local id
    id="$(slugify "$1")"
    rm -f -- \
        "$DATA_HOME/applications/appimage-$id.desktop" \
        "$DATA_HOME/icons/appimage-$id.png" \
        "$DATA_HOME/icons/appimage-$id.svg" \
        "$BIN_HOME/appimage-$id" \
        "$APPS_ROOT/$id/$id.AppImage"
    rmdir -- "$APPS_ROOT/$id" 2>/dev/null || true
    refresh_desktop_cache
    printf 'Removed %s.\n' "$id"
}

appimage="" app_name="" icon_source="" uninstall_id="" list_only=false
while (($#)); do
    case "$1" in
        --appimage) [[ $# -ge 2 ]] || exit 2; appimage="$2"; shift 2 ;;
        --name) [[ $# -ge 2 ]] || exit 2; app_name="$2"; shift 2 ;;
        --icon) [[ $# -ge 2 ]] || exit 2; icon_source="$2"; shift 2 ;;
        --uninstall) [[ $# -ge 2 ]] || exit 2; uninstall_id="$2"; shift 2 ;;
        --list) list_only=true; shift ;;
        --help|-h) usage; exit 0 ;;
        --*) printf 'Unknown option: %s\n' "$1" >&2; exit 2 ;;
        *) [[ -z "$appimage" ]] || { printf 'Only one AppImage may be selected.\n' >&2; exit 2; }; appimage="$1"; shift ;;
    esac
done

if $list_only; then
    [[ -z "$appimage$uninstall_id" ]] || { printf '%s\n' '--list cannot be combined with another action.' >&2; exit 2; }
    list_apps; exit 0
fi
if [[ -n "$uninstall_id" ]]; then
    [[ -z "$appimage" ]] || { printf '%s\n' '--uninstall cannot be combined with installation.' >&2; exit 2; }
    uninstall_app "$uninstall_id"; exit 0
fi
[[ -n "$appimage" ]] || { printf 'Select an AppImage with --appimage.\n' >&2; exit 2; }

appimage="$(realpath "$appimage")"
assert_appimage "$appimage"
[[ -n "$app_name" ]] || app_name="$(name_from_file "$appimage")"
if [[ "$app_name" == *$'\n'* || "$app_name" == *$'\r'* || -z "$app_name" ]]; then
    printf 'The application name must be one non-empty line.\n' >&2; exit 2
fi

app_id="$(slugify "$app_name")"
install_dir="$APPS_ROOT/$app_id"
installed_appimage="$install_dir/$app_id.AppImage"
launcher_file="$BIN_HOME/appimage-$app_id"
desktop_file="$DATA_HOME/applications/appimage-$app_id.desktop"

if [[ -z "$icon_source" ]]; then
    icon_source="$DEFAULT_ICON"
elif [[ ! -f "$icon_source" ]]; then
    printf 'Icon does not exist: %s\n' "$icon_source" >&2; exit 1
else
    icon_source="$(realpath "$icon_source")"
fi
extension="$(icon_type "$icon_source")"
icon_file="$DATA_HOME/icons/appimage-$app_id.$extension"

mkdir -p -- "$install_dir" "$BIN_HOME" "$DATA_HOME/applications" "$DATA_HOME/icons"
temp_appimage="$(mktemp "$install_dir/$app_id.AppImage.XXXXXX")"
temp_icon="$(mktemp "$DATA_HOME/icons/appimage-$app_id.$extension.XXXXXX")"
trap 'rm -f -- "$temp_appimage" "$temp_icon"' EXIT

install -m 0755 "$appimage" "$temp_appimage"
install -m 0644 "$icon_source" "$temp_icon"
mv -f -- "$temp_appimage" "$installed_appimage"
mv -f -- "$temp_icon" "$icon_file"
if [[ "$extension" == png ]]; then
    rm -f -- "$DATA_HOME/icons/appimage-$app_id.svg"
else
    rm -f -- "$DATA_HOME/icons/appimage-$app_id.png"
fi

printf '#!/usr/bin/env bash\nexec %q "$@"\n' "$installed_appimage" >"$launcher_file"
chmod 0755 "$launcher_file"
cat >"$desktop_file" <<EOF
[Desktop Entry]
Type=Application
Version=1.0
Name=${app_name}
Comment=Installed AppImage
Exec=${launcher_file} %U
Icon=${icon_file}
Terminal=false
Categories=Utility;
StartupNotify=true
EOF
chmod 0644 "$desktop_file"
if command -v desktop-file-validate >/dev/null 2>&1; then desktop-file-validate "$desktop_file"; fi
refresh_desktop_cache

printf 'Installed %s.\nApp ID: %s\nAppImage: %s\nDesktop entry: %s\n' \
    "$app_name" "$app_id" "$installed_appimage" "$desktop_file"
