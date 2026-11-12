import QtQuick
import qs.modules.common
import qs.services

Rectangle {
    id: root
    required property var widget
    property bool blurred: Config.options.background.widgets.blurWidgets
    property bool shadowed: Config.options.background.widgets.shadow
    property color tint: Appearance.colors.colLayer1
    property real tintOpacity: 1 - (Config.options.background.widgets.transparency ?? 0.45)
    property bool glass: true

    // niri: вместо копии обоев (FrostedGlass/FastBlurred) компоситор размывает фон под карточкой.
    readonly property bool niriBlur: WM.compositor === "niri" && ((root.glass && Config.options.background.widgets.glass.enable) || root.blurred)
    property Gradient niriClearFill: Gradient {
        GradientStop { position: 0.0; color: "transparent" }
        GradientStop { position: 1.0; color: "transparent" }
    }
    gradient: root.niriBlur ? root.niriClearFill : null
    Component.onCompleted: if (WM.compositor === "niri") WidgetBlur.register(root)
    Component.onDestruction: WidgetBlur.unregister(root)
    Connections {
        target: root.widget ?? null
        enabled: root.niriBlur
        function onScaleChanged() { WidgetBlur.poke() }
    }
    Connections {
        target: root
        enabled: root.niriBlur
        function onScaleChanged() { WidgetBlur.poke() }
    }
    Connections {
        target: root.widget ?? null
        enabled: root.niriBlur
        function onXChanged() { WidgetBlur.poke() }
        function onYChanged() { WidgetBlur.poke() }
    }
    Connections {
        target: root
        enabled: root.niriBlur
        function onXChanged() { WidgetBlur.poke() }
        function onYChanged() { WidgetBlur.poke() }
        function onWidthChanged() { WidgetBlur.poke() }
        function onHeightChanged() { WidgetBlur.poke() }
    }

    radius: Appearance.rounding?.verylarge ?? 30
    color: glass && Config.options.background.widgets.glass.enable ? "transparent" : Appearance.colors.colPrimaryContainer

    StyledRectangularShadow {
        target: root
        z: -2
        visible: root.shadowed
    }

    FrostedGlass {
        anchors.fill: parent
        blurSource: root.widget.wallpaperItem
        cardRadius: root.radius
        tint: Appearance.colors.colPrimaryContainer
        trackX: root.widget.x + root.x
        trackY: root.widget.y + root.y
        visible: !root.niriBlur && root.glass && Config.options.background.widgets.glass.enable
    }

    FastBlurred {
        anchors.fill: parent
        anchors.margins: root.blurred ? -1 : 0
        blurSource: root.widget.wallpaperItem
        cardRadius: root.radius + (root.blurred ? 1 : 0)
        tint: root.tint
        tintOpacity: root.tintOpacity
        trackX: root.widget.x + root.x
        trackY: root.widget.y + root.y
        visible: !root.niriBlur && root.blurred && !(root.glass && Config.options.background.widgets.glass.enable)
    }

    // niri: полупрозрачная заливка поверх размытия компоситора (цвет карточки, альфа 0.6)
    Rectangle {
        anchors.fill: parent
        z: -1
        radius: root.radius
        visible: root.niriBlur
        color: Qt.alpha(root.color.a > 0 ? Qt.rgba(root.color.r, root.color.g, root.color.b, 1) : Appearance.colors.colPrimaryContainer, root.tintOpacity)
    }
}
