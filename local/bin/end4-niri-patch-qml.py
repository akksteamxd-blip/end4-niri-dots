#!/usr/bin/env python3
"""Патчи QML-копии end4-niri: неподвижные обои + рабочие виджеты, ПКМ по воркспейсам,
часы на экране блокировки,
закрытие панелей по клику мимо и по Esc,
настоящее размытие под виджетами (ext-background-effect вместо копии обоев).

Меняет только файлы в ~/.config/quickshell/end4-niri (оригинал end4-pC для Hyprland не трогает).
Перед первой правкой каждого файла кладёт рядом копию <файл>.pre-niri-patch.
Файл правится целиком или не правится вовсе: если какой-то патч не нашёл свой фрагмент,
файл остаётся как был, а в отчёте будет причина. Повторный запуск безопасен.
Откат: скопируй .pre-niri-patch обратно поверх файла.
"""
import re
import shutil
from pathlib import Path

BASE = Path.home() / ".config/quickshell/end4-niri"

# (файл, название, регулярка, замена, маркер «уже применено»)
NEW_FILES = {
    "services/WidgetBlur.qml": 'pragma Singleton\nimport QtQuick\nimport Quickshell\n\n// Регион размытия под карточками виджетов на niri (протокол ext-background-effect).\n// Карточки (WidgetCard) регистрируются сами. Слотов фиксированное число (32), потому что\n// дочерние Region нельзя добавлять динамически. Сгенерировано end4-niri-patch-qml.py.\nSingleton {\n    id: root\n\n    property var cards: []\n\n    function register(card) {\n        if (root.cards.indexOf(card) === -1)\n            root.cards = root.cards.concat([card]);\n    }\n    function unregister(card) {\n        root.cards = root.cards.filter(c => c !== card);\n    }\n    function slotItem(i) {\n        const c = root.cards[i];\n        return (c && c.niriBlur && c.visible && c.width > 0 && c.opacity > 0.01) ? c : null;\n    }\n    function slotRadius(i) {\n        const c = root.cards[i];\n        return c ? Math.round(c.radius) : 0;\n    }\n\n    // Region сам не замечает, что родитель карточки (виджет) сдвинулся: после перетаскивания\n    // размытие оставалось на старом месте. Поэтому карточки вызывают poke(), а мы раз в кадр\n    // вручную сообщаем, что геометрия изменилась.\n    function poke() {\n        if (!pokeTimer.running)\n            pokeTimer.start();\n    }\n    Timer {\n        id: pokeTimer\n        interval: 16\n        onTriggered: root.region.changed()\n    }\n\n    readonly property Region region: Region {\n        Region { item: root.slotItem(0); radius: root.slotRadius(0) }\n        Region { item: root.slotItem(1); radius: root.slotRadius(1) }\n        Region { item: root.slotItem(2); radius: root.slotRadius(2) }\n        Region { item: root.slotItem(3); radius: root.slotRadius(3) }\n        Region { item: root.slotItem(4); radius: root.slotRadius(4) }\n        Region { item: root.slotItem(5); radius: root.slotRadius(5) }\n        Region { item: root.slotItem(6); radius: root.slotRadius(6) }\n        Region { item: root.slotItem(7); radius: root.slotRadius(7) }\n        Region { item: root.slotItem(8); radius: root.slotRadius(8) }\n        Region { item: root.slotItem(9); radius: root.slotRadius(9) }\n        Region { item: root.slotItem(10); radius: root.slotRadius(10) }\n        Region { item: root.slotItem(11); radius: root.slotRadius(11) }\n        Region { item: root.slotItem(12); radius: root.slotRadius(12) }\n        Region { item: root.slotItem(13); radius: root.slotRadius(13) }\n        Region { item: root.slotItem(14); radius: root.slotRadius(14) }\n        Region { item: root.slotItem(15); radius: root.slotRadius(15) }\n        Region { item: root.slotItem(16); radius: root.slotRadius(16) }\n        Region { item: root.slotItem(17); radius: root.slotRadius(17) }\n        Region { item: root.slotItem(18); radius: root.slotRadius(18) }\n        Region { item: root.slotItem(19); radius: root.slotRadius(19) }\n        Region { item: root.slotItem(20); radius: root.slotRadius(20) }\n        Region { item: root.slotItem(21); radius: root.slotRadius(21) }\n        Region { item: root.slotItem(22); radius: root.slotRadius(22) }\n        Region { item: root.slotItem(23); radius: root.slotRadius(23) }\n        Region { item: root.slotItem(24); radius: root.slotRadius(24) }\n        Region { item: root.slotItem(25); radius: root.slotRadius(25) }\n        Region { item: root.slotItem(26); radius: root.slotRadius(26) }\n        Region { item: root.slotItem(27); radius: root.slotRadius(27) }\n        Region { item: root.slotItem(28); radius: root.slotRadius(28) }\n        Region { item: root.slotItem(29); radius: root.slotRadius(29) }\n        Region { item: root.slotItem(30); radius: root.slotRadius(30) }\n        Region { item: root.slotItem(31); radius: root.slotRadius(31) }\n    }\n}\n',
}

PATCHES = [
    # --- 1. Backdrop (quickshell:wallpaper): резкие обои вместо размытой копии ---
    ("modules/ii/background/NiriBackdrop.qml", "backdrop: показывать картинку",
     r"(smooth: true\s*\n\s*)visible: false", r"\g<1>visible: true",
     ("regex", r"smooth: true\s*\n\s*visible: true")),
    ("modules/ii/background/NiriBackdrop.qml", "backdrop: убрать FastBlur",
     r"\n[ \t]*FastBlur \{[^}]*\}[ \t]*\n", "\n", ("absent", "FastBlur {")),
    # --- 2. Окно виджетов (quickshell:background): на niri не рисовать обои ---
    ("modules/ii/background/Background.qml", "background: previousWallpaper",
     r"(layer\.enabled: true\s*\n\s*)visible: !bgRoot\.videoRevealed(\s*\n\s*opacity: bgRoot\.videoRevealed \? 0 : 1)",
     r'\g<1>visible: WM.compositor !== "niri" && !bgRoot.videoRevealed\g<2>',
     'visible: WM.compositor !== "niri" && !bgRoot.videoRevealed'),
    ("modules/ii/background/Background.qml", "background: wallpaper",
     r"visible: !blurLoader\.active && !bgRoot\.videoRevealed",
     'visible: WM.compositor !== "niri" && !blurLoader.active && !bgRoot.videoRevealed',
     'visible: WM.compositor !== "niri" && !blurLoader.active && !bgRoot.videoRevealed'),
    ("modules/ii/background/Background.qml", "background: transitionEffect",
     r'visible: !blurLoader\.active && bgRoot\.wallpaperAnimation !== ""',
     'visible: WM.compositor !== "niri" && !blurLoader.active && bgRoot.wallpaperAnimation !== ""',
     'visible: WM.compositor !== "niri" && !blurLoader.active && bgRoot.wallpaperAnimation'),
    # --- 3. ПКМ по воркспейсам -> обзор niri ---
    ("modules/ii/bar/Workspaces.qml", "workspaces: ПКМ = обзор niri",
     r"GlobalStates\.overviewOpen = !GlobalStates\.overviewOpen;",
     'if (WM.compositor === "niri") WM.toggleOverview(); else GlobalStates.overviewOpen = !GlobalStates.overviewOpen;',
     "WM.toggleOverview()"),
    ("services/NiriBackend.qml", "NiriBackend.toggleOverview",
     r"([ \t]*)Process \{ id: actionProc \}",
     '\\g<1>function toggleOverview() {\n\\g<1>    actionProc.command = ["niri", "msg", "action", "toggle-overview"];\n'
     '\\g<1>    actionProc.running = true;\n\\g<1>}\n\n\\g<1>Process { id: actionProc }',
     "function toggleOverview()"),
    ("services/WM.qml", "WM.toggleOverview",
     r"([ \t]*)function switchWorkspace\(id\) \{ backend\?\.switchWorkspace\(id\) \}",
     '\\g<0>\n\\g<1>function toggleOverview() { if (backend && backend.toggleOverview) backend.toggleOverview() }',
     "function toggleOverview()"),
    # --- 4. Часы на экране блокировки (niri при блокировке рисует только поверхность блокировки) ---
    ("modules/ii/lock/LockSurface.qml", "lock: import часов",
     r"(?m)^import qs\.services[ \t]*\n",
     "\\g<0>import qs.modules.ii.background.widgets.clock as LockClock\n",
     "background.widgets.clock as LockClock"),
    ("modules/ii/lock/LockSurface.qml", "lock: ClockWidget на экране блокировки",
     r"FastBlur \{\s*anchors\.fill: parent\s*source: lockBgSource\s*radius: 0[^\n]*\n\s*\}",
     "\\g<0>\n\n"
     "            // Часы на экране блокировки: niri при блокировке не рисует слои шелла, поэтому часы\n"
     "            // из окна фона не видны. Только показ: ввод выключен, чтобы перетаскивание не\n"
     "            // перезаписало положение часов в конфиге.\n"
     "            LockClock.ClockWidget {\n"
     "                screenWidth: Math.round(parent.width)\n"
     "                screenHeight: Math.round(parent.height)\n"
     "                scaledScreenWidth: Math.round(parent.width)\n"
     "                scaledScreenHeight: Math.round(parent.height)\n"
     "                wallpaperScale: 1\n"
     '                placementStrategy: "free"\n'
     "                enabled: false\n"
     "            }",
     "LockClock.ClockWidget"),
    # --- 5. Закрытие панелей на niri: клик мимо (окно-ловушка) и Esc (Exclusive-фокус у панелей) ---
    ("services/GlobalFocusGrab.qml", "GlobalFocusGrab: import Wayland",
     r"(?m)^import Quickshell[ \t]*\n",
     "\\g<0>import Quickshell.Wayland\n",
     "import Quickshell.Wayland"),
    ("services/GlobalFocusGrab.qml", "GlobalFocusGrab: окно-ловушка для niri",
     r"\n\}[ \t]*\n?\Z",
     "\n" + "\n    // niri: у компоситора нет аналога HyprlandFocusGrab. Клик мимо панели ловит прозрачное окно\n    // на весь экран (слой Top); панели из dismissable на niri лежат на слое Overlay, то есть выше\n    // него, и по ним кликать можно. Esc обрабатывают сами панели (им на niri выдаётся Exclusive).\n    readonly property bool catcherActive: WM.compositor === \"niri\" && root.dismissable.length > 0\n\n    Variants {\n        model: Quickshell.screens\n        PanelWindow {\n            required property var modelData\n            screen: modelData\n            visible: root.catcherActive\n            color: \"transparent\"\n            exclusionMode: ExclusionMode.Ignore\n            WlrLayershell.layer: WlrLayer.Top\n            WlrLayershell.namespace: \"quickshell:focusCatcher\"\n            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None\n            anchors { top: true; bottom: true; left: true; right: true }\n            MouseArea {\n                anchors.fill: parent\n                acceptedButtons: Qt.AllButtons\n                onPressed: root.dismiss()\n            }\n        }\n    }\n" + "}\n",
     "quickshell:focusCatcher"),
    ("modules/ii/sidebarRight/SidebarRight.qml", "SidebarRight: слой Overlay + Exclusive на niri",
     r"(?m)^([ \t]*)WlrLayershell\.keyboardFocus: GlobalStates\.sidebarRightOpen \? WlrKeyboardFocus\.OnDemand : WlrKeyboardFocus\.None[ \t]*$",
     '\\g<1>WlrLayershell.layer: WM.compositor === "niri" ? WlrLayer.Overlay : WlrLayer.Top\n'
     '\\g<1>WlrLayershell.keyboardFocus: GlobalStates.sidebarRightOpen ? (WM.compositor === "niri" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None',
     'WlrLayer.Overlay : WlrLayer.Top'),
    ("modules/ii/sidebarLeft/SidebarLeft.qml", "SidebarLeft: слой Overlay + Exclusive на niri",
     r"(?m)^([ \t]*)WlrLayershell\.keyboardFocus: WlrKeyboardFocus\.OnDemand[ \t]*$",
     '\\g<1>WlrLayershell.layer: WM.compositor === "niri" ? WlrLayer.Overlay : WlrLayer.Top\n'
     '\\g<1>WlrLayershell.keyboardFocus: WM.compositor === "niri" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand',
     'WlrLayer.Overlay : WlrLayer.Top'),
    ("modules/ii/overview/Overview.qml", "Overview: слой Overlay на niri",
     r"WlrLayershell\.layer: WlrLayer\.Top",
     'WlrLayershell.layer: WM.compositor === "niri" ? WlrLayer.Overlay : WlrLayer.Top',
     'WlrLayer.Overlay : WlrLayer.Top'),
    ("modules/ii/overview/Overview.qml", "Overview: Exclusive на niri",
     r"GlobalStates\.overviewOpen \? WlrKeyboardFocus\.OnDemand : WlrKeyboardFocus\.None",
     'GlobalStates.overviewOpen ? (WM.compositor === "niri" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None',
     'WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand) : WlrKeyboardFocus.None'),
    # --- 6. Настоящее размытие под виджетами (niri 26.04 + Quickshell BackgroundEffect) ---
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: import services",
     r"(?m)^import qs\.modules\.common[ \t]*\n",
     "\\g<0>import qs.services\n",
     "import qs.services"),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: прозрачная заливка и регистрация на niri",
     r"(?m)^([ \t]*)property bool glass: true[ \t]*\n",
     "\\g<0>\n"
     "\\g<1>// niri: вместо копии обоев (FrostedGlass/FastBlurred) компоситор размывает фон под карточкой.\n"
     "\\g<1>readonly property bool niriBlur: WM.compositor === \"niri\"\n"
     "\\g<1>property Gradient niriClearFill: Gradient {\n"
     "\\g<1>    GradientStop { position: 0.0; color: \"transparent\" }\n"
     "\\g<1>    GradientStop { position: 1.0; color: \"transparent\" }\n"
     "\\g<1>}\n"
     "\\g<1>gradient: root.niriBlur ? root.niriClearFill : null\n"
     "\\g<1>Component.onCompleted: if (root.niriBlur) WidgetBlur.register(root)\n"
     "\\g<1>Component.onDestruction: WidgetBlur.unregister(root)\n",
     "WidgetBlur.register(root)"),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: FrostedGlass не рисовать на niri",
     r"visible: root\.glass && Config\.options\.background\.widgets\.glass\.enable",
     "visible: !root.niriBlur && root.glass && Config.options.background.widgets.glass.enable",
     "visible: !root.niriBlur && root.glass"),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: FastBlurred не рисовать на niri",
     r"visible: root\.blurred && !\(root\.glass && Config\.options\.background\.widgets\.glass\.enable\)",
     "visible: !root.niriBlur && root.blurred && !(root.glass && Config.options.background.widgets.glass.enable)",
     "visible: !root.niriBlur && root.blurred"),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: полупрозрачная заливка на niri",
     r"\n\}[ \t]*\n?\Z",
     "\n\n    // niri: полупрозрачная заливка поверх размытия компоситора (цвет карточки, альфа 0.6)\n"
     "    Rectangle {\n"
     "        anchors.fill: parent\n"
     "        z: -1\n"
     "        radius: root.radius\n"
     "        visible: root.niriBlur\n"
     "        color: Qt.alpha(root.color.a > 0 ? Qt.rgba(root.color.r, root.color.g, root.color.b, 1) : Appearance.colors.colPrimaryContainer, 0.6)\n"
     "    }\n}\n",
     "color: Qt.alpha(root.color.a > 0"),
    ("modules/ii/background/Background.qml", "background: размытие под виджетами",
     r"(?m)^([ \t]*)WlrLayershell\.namespace: \"quickshell:background\"[ \t]*$",
     "\\g<0>\n\\g<1>BackgroundEffect.blurRegion: WM.compositor === \"niri\" ? WidgetBlur.region : null",
     "BackgroundEffect.blurRegion"),
    # --- 7. Управление прозрачностью из меню виджетов + слежение за перетаскиванием ---
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: niriBlur уважает glass/blurWidgets",
     r'readonly property bool niriBlur: WM\.compositor === "niri"[ \t]*\n',
     'readonly property bool niriBlur: WM.compositor === "niri" && ((root.glass && Config.options.background.widgets.glass.enable) || root.blurred)\n',
     '|| root.blurred)'),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: регистрироваться всегда на niri",
     r"Component\.onCompleted: if \(root\.niriBlur\) WidgetBlur\.register\(root\)",
     'Component.onCompleted: if (WM.compositor === "niri") WidgetBlur.register(root)',
     'if (WM.compositor === "niri") WidgetBlur.register(root)'),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: прозрачность берётся из tintOpacity",
     r"Appearance\.colors\.colPrimaryContainer, 0\.6\)",
     "Appearance.colors.colPrimaryContainer, root.tintOpacity)",
     "colPrimaryContainer, root.tintOpacity)"),
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: обновлять регион при движении",
     r"(?m)^([ \t]*)Component\.onDestruction: WidgetBlur\.unregister\(root\)[ \t]*\n",
     "\\g<0>\\g<1>Connections {\n"
     "\\g<1>    target: root.widget ?? null\n"
     "\\g<1>    enabled: root.niriBlur\n"
     "\\g<1>    function onXChanged() { WidgetBlur.poke() }\n"
     "\\g<1>    function onYChanged() { WidgetBlur.poke() }\n"
     "\\g<1>}\n"
     "\\g<1>Connections {\n"
     "\\g<1>    target: root\n"
     "\\g<1>    enabled: root.niriBlur\n"
     "\\g<1>    function onXChanged() { WidgetBlur.poke() }\n"
     "\\g<1>    function onYChanged() { WidgetBlur.poke() }\n"
     "\\g<1>    function onWidthChanged() { WidgetBlur.poke() }\n"
     "\\g<1>    function onHeightChanged() { WidgetBlur.poke() }\n"
     "\\g<1>}\n",
     "WidgetBlur.poke()"),
    # --- 8. Размытие не отставало после отпускания виджета (он увеличивается на 5% пока его держат) ---
    ("modules/common/widgets/WidgetCard.qml", "WidgetCard: обновлять регион при смене масштаба",
     r"(?m)^([ \t]*)Component\.onDestruction: WidgetBlur\.unregister\(root\)[ \t]*\n",
     "\\g<0>\\g<1>Connections {\n"
     "\\g<1>    target: root.widget ?? null\n"
     "\\g<1>    enabled: root.niriBlur\n"
     "\\g<1>    function onScaleChanged() { WidgetBlur.poke() }\n"
     "\\g<1>}\n"
     "\\g<1>Connections {\n"
     "\\g<1>    target: root\n"
     "\\g<1>    enabled: root.niriBlur\n"
     "\\g<1>    function onScaleChanged() { WidgetBlur.poke() }\n"
     "\\g<1>}\n",
     "function onScaleChanged()"),
]


def is_applied(marker, text):
    """marker: строка (есть в тексте), ("absent", строка) или ("regex", шаблон)."""
    if not marker:
        return False
    if isinstance(marker, tuple):
        kind, val = marker
        return (val not in text) if kind == "absent" else bool(re.search(val, text))
    return marker in text


def create_new_files():
    """Создаёт новые файлы (если их нет или содержимое отличается)."""
    for rel, content in NEW_FILES.items():
        path = BASE / rel
        print(f"\n{rel}")
        if path.exists() and path.read_text(encoding="utf-8") == content:
            print("  уже создан")
            continue
        if path.exists():
            bak = path.with_name(path.name + ".pre-niri-patch")
            if not bak.exists():
                shutil.copy2(path, bak)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8")
        print("  записано")


def main():
    create_new_files()
    by_file = {}
    for rel, name, pat, repl, marker in PATCHES:
        by_file.setdefault(rel, []).append((name, pat, repl, marker))

    for rel, patches in by_file.items():
        path = BASE / rel
        print(f"\n{rel}")
        if not path.exists():
            print("  ФАЙЛА НЕТ, пропущено")
            continue
        text = path.read_text(encoding="utf-8")
        new, ok = text, True
        for name, pat, repl, marker in patches:
            if is_applied(marker, new):
                print(f"  уже применено: {name}")
                continue
            n = len(re.findall(pat, new))
            if n != 1:
                print(f"  НЕ ПРИМЕНЕНО: {name} (найдено совпадений: {n}, ожидалось 1)")
                ok = False
                continue
            new = re.sub(pat, repl, new, count=1)
            print(f"  ок: {name}")
        if not ok:
            print("  файл не изменён (чинить нужно по отчёту выше)")
            continue
        if new != text:
            bak = path.with_name(path.name + ".pre-niri-patch")
            if not bak.exists():
                shutil.copy2(path, bak)
            path.write_text(new, encoding="utf-8")
            print("  записано")
        else:
            print("  без изменений")


if __name__ == "__main__":
    main()
