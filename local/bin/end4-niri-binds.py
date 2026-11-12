#!/usr/bin/env python3
"""Переносит шелл-бинды end4-pC из Hyprland в сессию «Niri + end4».

Читает:  ~/.config/hypr/hyprland/keybinds.lua   (ничего в нём не меняет)
Пишет:   ~/.config/niri-end4/cfg/end4-binds.kdl (старая версия -> end4-binds.kdl.bak)
Может переименовать клавишу у бинда в ~/.config/niri-end4/cfg/keybinds.kdl
(первая копия -> keybinds.kdl.bak-end4), когда его клавиша нужна шеллу.
Не трогает ~/.config/niri (niri + Noctalia).

Если сочетание Hyprland занято биндом niri:
  1) бинд niri переезжает на Mod+Alt+<клавиша> (если это однострочный бинд и там свободно),
     а клавиша достаётся шеллу;
  2) для клавиш из --keep-niri (по умолчанию Mod+J, Mod+K, Mod+O) бинд niri остаётся,
     а шелл получает вариант с Alt;
  3) иначе бинд шелла пропускается (так сохраняется аварийный CTRL+ALT+Delete = quit).
После записи конфиг проверяется через `niri validate`; при ошибке всё откатывается.
"""
import argparse
import os
import re
import subprocess
from pathlib import Path

HOME = Path.home()
LUA = HOME / ".config/hypr/hyprland/keybinds.lua"
NIRI_DIR = HOME / ".config/niri-end4"
NIRI_KEYS = NIRI_DIR / "cfg/keybinds.kdl"
OUT = NIRI_DIR / "cfg/end4-binds.kdl"
QS = "qs -c end4-niri ipc call"

# global-шорткат Hyprland (quickshell:<имя>) -> "<target> <function>" из IpcHandler шелла
GLOBAL = {
    "sidebarLeftToggle": "sidebarLeft toggle",
    "sidebarRightToggle": "sidebarRight toggle",
    "oskToggle": "osk toggle",
    "mediaControlsToggle": "mediaControls toggle",
    "overlayToggle": "overlay toggle",
    "sessionToggle": "session toggle",
    "barToggle": "bar toggle",
    "wallpaperSelectorToggle": "wallpaperSelector toggle",
    "wallpaperSelectorRandom": "wallpaperSelector random",
    "regionScreenshot": "region screenshot",
    "regionSearch": "region search",
    "regionOcr": "region ocr",
    "regionRecord": "region record",
    "screenTranslate": "screenTranslator translate",
}

# Не из Hyprland: (сочетание, подпись, команда, allow-when-locked)
EXTRA = [
    ("Mod+D", "end4: search", f"{QS} search toggle", False),
    ("Mod+Shift+S", "end4: settings", f"{QS} settings toggle", False),
    ("Mod+Shift+Q", "end4: session menu", f"{QS} session toggle", False),
    ("Mod+Alt+L", "end4: lock", f"{QS} lock activate", False),
    ("XF86AudioRaiseVolume", "", "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+", True),
    ("XF86AudioLowerVolume", "", "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-", True),
    ("XF86AudioMute", "", "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle", True),
    ("XF86AudioMicMute", "", "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle", True),
    ("XF86AudioPlay", "", f"{QS} mpris playPause", True),
    ("XF86AudioPause", "", f"{QS} mpris pauseAll", True),
    ("XF86AudioNext", "", f"{QS} mpris next", True),
    ("XF86AudioPrev", "", f"{QS} mpris previous", True),
    ("XF86MonBrightnessUp", "", f"{QS} brightness increment", True),
    ("XF86MonBrightnessDown", "", f"{QS} brightness decrement", True),
]

MOD_ALIASES = {"super": "mod", "win": "mod", "mod": "mod", "ctrl": "ctrl",
               "control": "ctrl", "alt": "alt", "shift": "shift"}
ORDER = ["mod", "ctrl", "alt", "shift"]
PRETTY = {"mod": "Mod", "ctrl": "Ctrl", "alt": "Alt", "shift": "Shift"}
BIND_RE = re.compile(r"^(\s+)([A-Za-z0-9_]+(?:\+[A-Za-z0-9_]+)+|XF86[A-Za-z0-9_]+)\b([^{]*\{.*)$")


def split_combo(combo):
    """'SUPER + ALT + A' -> ({'mod','alt'}, 'A'); None для одиночных модификаторов и мыши."""
    mods, key = set(), None
    for part in (p.strip() for p in combo.split("+")):
        low = part.lower()
        if not part:
            continue
        if low in MOD_ALIASES:
            mods.add(MOD_ALIASES[low])
        elif low[:-2] in MOD_ALIASES and low.endswith(("_l", "_r")):
            return None
        elif low.startswith(("mouse", "code:")):
            return None
        else:
            key = part
    return (mods, key) if key else None


def fmt(mods, key):
    k = key.upper() if len(key) == 1 else key
    return "+".join([PRETTY[m] for m in ORDER if m in mods] + [k])


def norm(mods, key):
    return "+".join([m for m in ORDER if m in mods] + [key.lower()])


def read_niri_binds(lines):
    """norm-ключ -> (номер строки, можно ли безопасно переименовать клавишу)."""
    found = {}
    for idx, line in enumerate(lines):
        if line.strip().startswith("//"):
            continue
        m = BIND_RE.match(line)
        sc = split_combo(m.group(2)) if m else None
        if not sc:
            continue
        body = re.sub(r"\s*//.*$", "", line).rstrip()
        one_liner = body.endswith("}") and body.count("{") == body.count("}")
        found.setdefault(norm(*sc), (idx, one_liner))
    return found


def uniq(items):
    seen, out = set(), []
    for it in items:
        if it not in seen:
            seen.add(it)
            out.append(it)
    return out


def parse_lua():
    """Возвращает (binds, unmapped, mod_only, leftovers)."""
    lines = LUA.read_text(encoding="utf-8").splitlines()
    binds, unmapped, mod_only, leftovers = [], [], [], []
    for i, line in enumerate(lines):
        m = re.search(r'hl\.bind\(\s*"([^"]+)"', line)
        if not m:
            continue
        combo = m.group(1)
        chunk = " ".join(lines[i:i + 4])
        nxt = chunk.find("hl.bind(", chunk.find("hl.bind(") + 1)
        if nxt != -1:
            chunk = chunk[:nxt]
        g = re.search(r"quickshell:(\w+)", chunk)
        q = re.search(r'qsIpcCall\s*\.\.\s*"\s*(\w+)\s+(\w+)([^"]*)"', chunk)
        if not (g or q or "qsIpcCall" in chunk or "qsIsAlive" in chunk):
            continue
        sc = split_combo(combo)
        if sc is None:
            if g:
                mod_only.append((combo, g.group(1)))
            continue
        if g and g.group(1) in GLOBAL:
            binds.append((sc, GLOBAL[g.group(1)], combo))
        elif g:
            unmapped.append((combo, g.group(1)))
        elif q:
            binds.append((sc, f"{q.group(1)} {q.group(2)}{q.group(3).rstrip()}", combo))
        elif "qsIsAlive" in chunk:
            continue  # запасной вариант Hyprland на случай, когда шелл не запущен
        else:
            flat = re.sub(r"\s+", " ", chunk).strip()[:220]
            leftovers.append(f"{i + 1}: {flat}")
    return binds, uniq(unmapped), uniq(mod_only), leftovers


def main():
    ap = argparse.ArgumentParser(description="Бинды end4 из Hyprland -> niri-end4")
    ap.add_argument("--keep-niri", nargs="*", default=["Mod+J", "Mod+K", "Mod+O"], metavar="KEY",
                    help="клавиши, где бинд niri остаётся (по умолчанию Mod+J Mod+K Mod+O; "
                         "без значений = не защищать ничего)")
    ap.add_argument("--dry-run", action="store_true", help="только показать план, ничего не писать")
    args = ap.parse_args()
    keep = set()
    for k in args.keep_niri:
        sc = split_combo(k)
        if sc:
            keep.add(norm(*sc))

    if not LUA.exists():
        raise SystemExit(f"Нет файла {LUA}")
    old_keys = NIRI_KEYS.read_text(encoding="utf-8") if NIRI_KEYS.exists() else None
    old_out = OUT.read_text(encoding="utf-8") if OUT.exists() else None
    key_lines = old_keys.splitlines() if old_keys is not None else []
    niri = read_niri_binds(key_lines)
    generated, entries, notes, moved = set(), [], [], []

    def use(label, mods, key, title, cmd, locked, why=""):
        generated.add(norm(mods, key))
        entries.append((fmt(mods, key), title, cmd, locked))
        notes.append(f"  {label:<26} -> {fmt(mods, key):<18} {title or cmd}" + (f"  [{why}]" if why else ""))

    def assign(label, mods, key, title, cmd, locked, extra=False):
        n = norm(mods, key)
        can_alt = "mod" in mods and "alt" not in mods and not key.startswith("XF86")
        alt = (set(mods) | {"alt"}) if can_alt else None
        alt_free = can_alt and norm(alt, key) not in niri and norm(alt, key) not in generated
        if n in generated:
            if extra and alt_free:
                use(label, alt, key, title, cmd, locked, "клавиша занята биндом из Hyprland, взял вариант с Alt")
            else:
                notes.append(f"  ПРОПУЩЕНО  {label:<26} {title or cmd}  (уже назначено выше)")
        elif n not in niri:
            use(label, mods, key, title, cmd, locked)
        else:
            idx, one_liner = niri[n]
            if n not in keep and one_liner and alt_free:
                old = key_lines[idx]
                token = fmt(alt, key)
                key_lines[idx] = re.sub(r"^(\s+)\S+", lambda mm: mm.group(1) + token, old, count=1)
                niri[norm(alt, key)] = niri.pop(n)
                moved.append((old.strip(), key_lines[idx].strip()))
                use(label, mods, key, title, cmd, locked, f"бинд niri перенесён на {token}")
            elif alt_free:
                use(label, alt, key, title, cmd, locked, "оставил бинд niri, взял вариант с Alt")
            else:
                notes.append(f"  ПРОПУЩЕНО  {label:<26} {title or cmd}  (занято в niri)")

    binds, unmapped, mod_only, leftovers = parse_lua()
    for (mods, key), action, combo in binds:
        xf = key.startswith("XF86")
        assign(combo, mods, key, "" if xf else f"end4: {action}", f"{QS} {action}", xf)
    for combo, title, cmd, locked in EXTRA:
        mods, key = split_combo(combo)
        assign(combo, mods, key, title, cmd, locked, extra=True)

    kdl = ["// Сгенерировано end4-niri-binds.py — правь скрипт, а не этот файл.", "binds {"]
    for key, title, cmd, locked in entries:
        props = " allow-when-locked=true" if locked else ""
        if title:
            props += ' hotkey-overlay-title="%s"' % title.replace("\\", "\\\\").replace('"', '\\"')
        safe_cmd = cmd.replace("\\", "\\\\").replace('"', '\\"')
        kdl.append(f'    {key}{props} {{ spawn-sh "{safe_cmd}"; }}')
    kdl.append("}")

    print("Бинды (Hyprland -> niri-end4):")
    print("\n".join(notes))
    if moved:
        print("\nИзменено в niri-end4/cfg/keybinds.kdl (твои бинды niri сохранены, клавиша другая):")
        for old, new in moved:
            print(f"  было:  {old}\n  стало: {new}")
    if mod_only:
        print("\nНе перенесено (niri не умеет одиночный модификатор / зажатие):")
        for combo, name in mod_only:
            print(f"  {combo:<26} {name}")
    if unmapped:
        print("\nНет IPC-обработчика в шелле, на niri пока не работает:")
        for combo, name in unmapped:
            print(f"  {combo:<26} quickshell:{name}")
    if leftovers:
        print("\nНе удалось разобрать автоматически (пришли мне эти строки):")
        print("\n".join("  " + s for s in leftovers))
    if args.dry_run:
        print("\n--dry-run: ничего не записано.")
        return

    if moved and old_keys is not None:
        bak = NIRI_KEYS.with_name("keybinds.kdl.bak-end4")
        if not bak.exists():
            bak.write_text(old_keys, encoding="utf-8")
        NIRI_KEYS.write_text("\n".join(key_lines) + ("\n" if old_keys.endswith("\n") else ""), encoding="utf-8")
    if old_out is not None:
        OUT.with_suffix(".kdl.bak").write_text(old_out, encoding="utf-8")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(kdl) + "\n", encoding="utf-8")

    env = dict(os.environ, NIRI_CONFIG=str(NIRI_DIR / "config.kdl"))
    try:
        r = subprocess.run(["niri", "validate"], env=env, capture_output=True, text=True)
    except FileNotFoundError:
        print("\nniri не найден в PATH, проверка пропущена.")
        return
    if r.returncode == 0:
        print(f"\nГотово: {OUT} (niri validate: ок)")
        return
    if old_keys is not None:
        NIRI_KEYS.write_text(old_keys, encoding="utf-8")
    if old_out is not None:
        OUT.write_text(old_out, encoding="utf-8")
    else:
        OUT.unlink()
    print("\nniri validate нашёл ошибку, файлы откатаны:")
    print((r.stdout + r.stderr).strip())
    raise SystemExit(1)


if __name__ == "__main__":
    main()
