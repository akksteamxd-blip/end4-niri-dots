#!/usr/bin/env bash
# end4-niri uninstaller.
# For every path install.sh manages:
#   * if a backup exists (created by install.sh) -> restore it
#   * otherwise -> remove the freshly installed path
set -euo pipefail

HOME_DIR="${HOME:?HOME is not set}"
BACKUP_ROOT="${XDG_STATE_HOME:-$HOME_DIR/.local/state}/end4-niri-dots-backup"

info() { printf '\033[36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[!]\033[0m %s\n' "$*"; }

LATEST="$(ls -1d "$BACKUP_ROOT"/*/ 2>/dev/null | sort | tail -1 || true)"

if [[ -n "$LATEST" ]]; then
    info "Restoring from backup: $LATEST"
else
    warn "No backup found — installed paths will be removed."
    read -r -p "Remove end4-niri config and ~/.local/bin/end4-niri*? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || { echo "Aborted."; exit 0; }
fi

# handle <backup-relative-path> <absolute-destination>
handle() {
    local rel="$1" dest="$2"
    if [[ -n "$LATEST" && -e "$LATEST/$rel" ]]; then
        info "restore: $dest"
        rm -rf "$dest"
        mkdir -p "$(dirname "$dest")"
        cp -a "$LATEST/$rel" "$dest"
    else
        info "remove:  $dest"
        rm -rf "$dest"
    fi
}

# Config directories
handle "config/quickshell/end4-niri"       "$HOME_DIR/.config/quickshell/end4-niri"
handle "config/niri-end4"                  "$HOME_DIR/.config/niri-end4"
handle "config/illogical-impulse-niri"     "$HOME_DIR/.config/illogical-impulse-niri"

# Helper scripts
for f in end4-niri end4-niri-session end4-niri-kill end4-niri-binds.py end4-niri-patch-qml.py; do
    handle "local/bin/$f" "$HOME_DIR/.local/bin/$f"
done

# Session files (both possible locations)
handle "ignore-wayland-user" "$HOME_DIR/.local/share/wayland-sessions/niri-end4.desktop"
if [[ -f /usr/share/wayland-sessions/niri-end4.desktop ]]; then
    info "system session file left in place: /usr/share/wayland-sessions/niri-end4.desktop"
    warn "remove it manually if needed:  sudo rm /usr/share/wayland-sessions/niri-end4.desktop"
fi

cat <<EOF

$(info "Готово. Перезайди в сессию, чтобы изменения применились.")
EOF
