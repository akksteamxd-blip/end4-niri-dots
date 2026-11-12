#!/usr/bin/env bash
# Re-copy the live configs from $HOME into this repo (so you can commit updates).
# Run from anywhere:  ./sync.sh
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
H="${HOME:?HOME is not set}"

info() { printf '\033[36m==>\033[0m %s\n' "$*"; }

info "quickshell/end4-niri"
rsync -a --delete \
    --exclude='.git' --exclude='screenshots' --exclude='*.pre-niri-patch' \
    --exclude='*.bak' --exclude='*.bak-*' --exclude='*.save' \
    "$H/.config/quickshell/end4-niri/" "$SRC/config/quickshell/end4-niri/"

info "niri-end4"
rsync -a --delete \
    --exclude='*.bak' --exclude='*.bak-*' --exclude='*.save' \
    "$H/.config/niri-end4/" "$SRC/config/niri-end4/"

info "illogical-impulse-niri"
rsync -a --delete \
    --exclude='config.json.bak' --exclude='config.json.pre-lockclock' \
    --exclude='installed_listfile' --exclude='installed_true' \
    "$H/.config/illogical-impulse-niri/" "$SRC/config/illogical-impulse-niri/"

info "helper scripts"
cp "$H/.local/bin/end4-niri" "$H/.local/bin/end4-niri-session" \
   "$H/.local/bin/end4-niri-kill" "$H/.local/bin/end4-niri-binds.py" \
   "$H/.local/bin/end4-niri-patch-qml.py" "$SRC/local/bin/"

info "done. Review with 'git status', then commit + push."
