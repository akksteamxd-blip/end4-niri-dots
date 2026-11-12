#!/usr/bin/env bash
# end4-niri installer — copies the end4-niri quickshell + niri-end4 config into $HOME.
# Idempotent: existing files are backed up before being overwritten.
#
# Usage:
#   ./install.sh            install configs into $HOME
#   ./install.sh --deps     also install Arch dependencies (needs yay)
#   ./install.sh --system   install the wayland session file into /usr/share (sudo)
#   ./install.sh --no-backup  skip the backup step (not recommended)
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOME_DIR="${HOME:?HOME is not set}"
STAMP="$(date +%Y%m%d-%H%M%S)"
BACKUP_DIR="${XDG_STATE_HOME:-$HOME_DIR/.local/state}/end4-niri-dots-backup/$STAMP"

INSTALL_DEPS=0
INSTALL_SYSTEM=0
DO_BACKUP=1

for arg in "$@"; do
    case "$arg" in
        --deps) INSTALL_DEPS=1 ;;
        --system) INSTALL_SYSTEM=1 ;;
        --no-backup) DO_BACKUP=0 ;;
        -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 1 ;;
    esac
done

info() { printf '\033[36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[33m[!]\033[0m %s\n' "$*"; }

# --- 1. dependencies (optional) -------------------------------------------------
if [[ "$INSTALL_DEPS" == 1 ]]; then
    if ! command -v pacman >/dev/null 2>&1; then
        warn "pacman not found — skipping dependency install. See deps-arch.txt."
    else
        if ! command -v yay >/dev/null 2>&1; then
            warn "yay not found. Install yay or install the packages from deps-arch.txt manually."
        else
            info "Installing dependencies from deps-arch.txt (this can take a while)..."
            mapfile -t PKGS < <(grep -v '^\s*#' "$SRC/deps-arch.txt" | grep -v '^\s*$')
            yay -S --needed --noconfirm "${PKGS[@]}"
        fi
    fi
fi

# --- 1b. python venv used by the shell's scripts --------------------------------
VENV_DIR="${XDG_STATE_HOME:-$HOME_DIR/.local/state}/quickshell/.venv"
if [[ ! -x "$VENV_DIR/bin/python" ]]; then
    if command -v uv >/dev/null 2>&1; then
        info "Creating python venv -> $VENV_DIR (CPython 3.12)"
        # Shell scripts expect a 3.12 venv; uv can fetch the interpreter itself.
        uv venv --python 3.12 "$VENV_DIR" || uv venv "$VENV_DIR" || true
        if VIRTUAL_ENV="$VENV_DIR" uv pip install -r "$SRC/python/requirements.in"; then
            info "python venv ready"
        else
            warn "python venv setup failed (see errors above). The shell will still start,"
            warn "but colour-scheme / wallpaper scripts may not work until it's fixed."
        fi
    else
        warn "uv not found; shell scripts that need the python venv may not work."
        warn "Install 'uv', then run:  uv venv --python 3.12 \"$VENV_DIR\" && VIRTUAL_ENV=\"$VENV_DIR\" uv pip install -r python/requirements.in"
    fi
else
    info "python venv already exists: $VENV_DIR"
fi

# --- 2. backup ------------------------------------------------------------------
backup_if_exists() {
    local target="$1" rel="$2"
    if [[ -e "$target" && "$DO_BACKUP" == 1 ]]; then
        mkdir -p "$BACKUP_DIR/$(dirname "$rel")"
        info "backup: $target -> $BACKUP_DIR/$rel"
        cp -a "$target" "$BACKUP_DIR/$rel"
    fi
}

backup_if_exists "$HOME_DIR/.config/quickshell/end4-niri" "config/quickshell/end4-niri"
backup_if_exists "$HOME_DIR/.config/niri-end4" "config/niri-end4"
backup_if_exists "$HOME_DIR/.config/illogical-impulse-niri" "config/illogical-impulse-niri"
for f in end4-niri end4-niri-session end4-niri-kill end4-niri-binds.py end4-niri-patch-qml.py; do
    backup_if_exists "$HOME_DIR/.local/bin/$f" "local/bin/$f"
done

# --- 3. copy configs ------------------------------------------------------------
info "Installing shell config -> ~/.config/quickshell/end4-niri"
mkdir -p "$HOME_DIR/.config/quickshell"
cp -a "$SRC/config/quickshell/end4-niri" "$HOME_DIR/.config/quickshell/"

info "Installing niri config -> ~/.config/niri-end4"
mkdir -p "$HOME_DIR/.config/niri-end4"
cp -a "$SRC/config/niri-end4/." "$HOME_DIR/.config/niri-end4/"

info "Installing shell settings -> ~/.config/illogical-impulse-niri"
mkdir -p "$HOME_DIR/.config/illogical-impulse-niri"
cp -a "$SRC/config/illogical-impulse-niri/." "$HOME_DIR/.config/illogical-impulse-niri/"

info "Installing helper scripts -> ~/.local/bin"
mkdir -p "$HOME_DIR/.local/bin"
cp -a "$SRC/local/bin/." "$HOME_DIR/.local/bin/"
chmod +x "$HOME_DIR/.local/bin/end4-niri" \
         "$HOME_DIR/.local/bin/end4-niri-session" \
         "$HOME_DIR/.local/bin/end4-niri-kill"
chmod +x "$HOME_DIR/.local/bin/end4-niri-binds.py" \
         "$HOME_DIR/.local/bin/end4-niri-patch-qml.py" 2>/dev/null || true

# --- 4. wayland session file ----------------------------------------------------
render_session() { sed "s|@HOME@|$HOME_DIR|g" "$SRC/wayland-sessions/niri-end4.desktop.in"; }

if [[ "$INSTALL_SYSTEM" == 1 ]]; then
    info "Installing session file -> /usr/share/wayland-sessions/niri-end4.desktop (sudo)"
    render_session | sudo tee /usr/share/wayland-sessions/niri-end4.desktop >/dev/null
else
    info "Installing session file -> ~/.local/share/wayland-sessions/niri-end4.desktop"
    mkdir -p "$HOME_DIR/.local/share/wayland-sessions"
    render_session > "$HOME_DIR/.local/share/wayland-sessions/niri-end4.desktop"
fi

# --- 5. done --------------------------------------------------------------------
cat <<EOF

$(info "Готово.")

Дальше:
  1) Убедись, что зависимости установлены (./install.sh --deps или deps-arch.txt).
  2) Перезайди в сессию и выбери "Niri + end4" в меню входа
     (или запусти вручную: env NIRI_CONFIG=\$HOME/.config/niri-end4/config.kdl niri-session).
  3) Настрой под себя ~/.config/niri-end4/cfg/display.kdl (имя монитора/разрешение/масштаб).
  4) Если shell не появился — смотри лог: qs -c end4-niri log

Откат: ./uninstall.sh   (вернёт последний бэкап)
Бэкап этого запуска: $BACKUP_DIR
EOF
