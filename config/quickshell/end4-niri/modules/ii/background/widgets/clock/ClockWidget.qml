import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.common.widgets.widgetCanvas
import qs.modules.ii.background.widgets

AbstractBackgroundWidget {
    id: root

    configEntryName: "clock"
    alwaysDraggable: true

    implicitHeight: contentColumn.implicitHeight
    implicitWidth: contentColumn.implicitWidth

    readonly property string clockStyle: GlobalStates.screenLocked ? Config.options.background.widgets.clock.styleLocked : Config.options.background.widgets.clock.style
    // On niri the desktop clock is covered by the lock surface, which draws its own clock.
    // Moving the hidden desktop clock to the center as well only makes the lock fade look
    // like two clocks flying at once, so keep it at its normal place there.
    readonly property bool forceCenter: (GlobalStates.screenLocked && Config.options.lock.centerClock
        && (root.isLockSurfaceClock || WM.compositor !== "niri"))
    readonly property bool shouldShow: (!Config.options.background.widgets.clock.showOnlyWhenLocked || GlobalStates.screenLocked)
    readonly property string customClockColorKey: Config.options.background.widgets.clock.color ?? ""
    readonly property color resolvedClockColor: {
        if (customClockColorKey === "") return root.colText;
        const propName = "col" + customClockColorKey.charAt(0).toUpperCase() + customClockColorKey.slice(1);
        return Appearance.colors[propName] ?? root.colText;
    }
    property bool wallpaperSafetyTriggered: false
    needsColText: clockStyle === "digital" || clockStyle === "daily"

    // The lock surface lives in a separate Wayland surface. Remember where the clock is
    // on the desktop so its copy on the lock screen can start from the same point instead
    // of animating in from the top-left corner.
    property bool isLockSurfaceClock: false
    property string screenName: ""

    x: forceCenter ? ((root.screenWidth - root.width) / 2) : targetX
    y: forceCenter ? ((root.screenHeight - root.height) / 2) : targetY
    visibleWhenLocked: true

    function rememberDesktopPosition() {
        if (root.isLockSurfaceClock || !root.screenName || GlobalStates.screenLocked) return
        GlobalStates.setDesktopClockPosition(root.screenName, root.x, root.y)
    }
    onXChanged: rememberDesktopPosition()
    onYChanged: rememberDesktopPosition()

    // The lock‑surface copy is created before the parent LockSurface resolves its
    // screenName, and before the Wayland surface has its final geometry.
    // Keep retrying until both are available, then fly to centre.
    Component.onCompleted: {
        if (root.isLockSurfaceClock) lockEntrancePoller.start()
    }

    Timer {
        id: lockEntrancePoller
        interval: 50
        repeat: true
        property int tries: 0
        onTriggered: {
            tries++
            if (!root.screenName || root.screenWidth <= 0 || root.screenHeight <= 0) {
                if (tries >= 60) {
                    // 60 × 50 ms = 3 s – bail out.
                    stop()
                }
                return
            }
            stop()

            // Disable the regular Behavior while we run the explicit animation.
            root.animateXPos = false
            root.animateYPos = false

            // Snap to the desktop position first so the animation starts from there.
            var pos = GlobalStates.desktopClockPosition(root.screenName)
            if (pos) {
                root.x = pos.x
                root.y = pos.y
            } else {
                root.x = 0
                root.y = 0
            }

            // Now animate from that snap position to the screen centre.
            lockFlyX.from = root.x
            lockFlyY.from = root.y
            lockFlyX.to = (root.screenWidth - root.width) / 2
            lockFlyY.to = (root.screenHeight - root.height) / 2
            lockFlyToCenter.start()
        }
    }

    ParallelAnimation {
        id: lockFlyToCenter
        NumberAnimation {
            id: lockFlyX
            target: root
            property: "x"
            duration: Appearance.animation.elementMove.duration
            easing.type: Appearance.animation.elementMove.type
            easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
        }
        NumberAnimation {
            id: lockFlyY
            target: root
            property: "y"
            duration: Appearance.animation.elementMove.duration
            easing.type: Appearance.animation.elementMove.type
            easing.bezierCurve: Appearance.animation.elementMove.bezierCurve
        }
        onStopped: {
            // Restore the centred binding and re‑enable the Behavior.
            root.x = Qt.binding(() => root.forceCenter ? ((root.screenWidth - root.width) / 2) : root.targetX)
            root.y = Qt.binding(() => root.forceCenter ? ((root.screenHeight - root.height) / 2) : root.targetY)
            root.animateXPos = true
            root.animateYPos = true
        }
    }

    function restoreXYBinding() {
        root.x = Qt.binding(() => root.forceCenter ? ((root.screenWidth - root.width) / 2) : root.targetX);
        root.y = Qt.binding(() => root.forceCenter ? ((root.screenHeight - root.height) / 2) : root.targetY);
        root.z = Qt.binding(() => root.targetZ);
    }

    property var textHorizontalAlignment: {
        if (!Config.options.background.widgets.clock.digital.adaptiveAlignment || root.forceCenter || Config.options.background.widgets.clock.digital.vertical) 
            return Text.AlignHCenter;
        if (root.x < root.scaledScreenWidth / 3)
            return Text.AlignLeft;
        if (root.x > root.scaledScreenWidth * 2 / 3)
            return Text.AlignRight;
        return Text.AlignHCenter;
    }

    Column {
        id: contentColumn
        anchors.centerIn: parent
        spacing: 10

        FadeLoader {
            id: cookieClockLoader
            anchors.horizontalCenter: parent.horizontalCenter
            shown: root.clockStyle === "cookie" && (root.shouldShow)
            fade: false
            sourceComponent: CookieClock {
                anchors.horizontalCenter: parent.horizontalCenter
                wallpaperItem: root.wallpaperItem
                originX: root.x
                originY: root.y
            }
        }

        FadeLoader {
            id: digitalClockLoader
            anchors.horizontalCenter: parent.horizontalCenter
            shown: root.clockStyle === "digital" && (root.shouldShow)
            fade: false
            sourceComponent: DigitalClock {
                colText: root.resolvedClockColor
                textHorizontalAlignment: root.textHorizontalAlignment
            }
        }

        FadeLoader {
            id: dailyClockLoader
            anchors.horizontalCenter: parent.horizontalCenter
            shown: root.clockStyle === "daily" && (root.shouldShow)
            fade: false
            sourceComponent: DailyClock {
                colText: root.resolvedClockColor
            }
        }

        FadeLoader {
            id: pixelClockLoader
            anchors.horizontalCenter: parent.horizontalCenter
            shown: root.clockStyle === "pixel" && (root.shouldShow)
            fade: false
            sourceComponent: PixelClock {
                wallpaperItem: root.wallpaperItem
                originX: root.x
                originY: root.y
            }
        }

        FadeLoader {
            id: quoteLoader
            anchors.horizontalCenter: parent.horizontalCenter
            shown: Config.options.background.widgets.clock.quote.enable && (root.clockStyle === "pixel" || root.clockStyle === "cookie") && Config.options.background.widgets.clock.quote.text !== "" && root.shouldShow
            sourceComponent: CookieQuote {}
        }

        StatusRow {
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    component StatusRow: Item {
        id: statusText
        implicitHeight: statusTextBg.implicitHeight
        implicitWidth: statusTextBg.implicitWidth
        StyledRectangularShadow {
            target: statusTextBg
            visible: statusTextBg.visible && root.clockStyle === "cookie"
            opacity: statusTextBg.opacity
        }
        Rectangle {
            id: statusTextBg
            anchors.centerIn: parent
            clip: true
            opacity: (safetyStatusText.shown || lockStatusText.shown) ? 1 : 0
            visible: opacity > 0
            implicitHeight: statusTextRow.implicitHeight + 5 * 2
            implicitWidth: statusTextRow.implicitWidth + 5 * 2
            radius: Appearance.rounding.small
            color: ColorUtils.transparentize(Appearance.colors.colSecondaryContainer, root.clockStyle === "cookie" ? 0 : 1)

            Behavior on implicitWidth {
                animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
            }
            Behavior on implicitHeight {
                animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
            }
            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }

            RowLayout {
                id: statusTextRow
                anchors.centerIn: parent
                spacing: 14
                Item {
                    Layout.fillWidth: root.textHorizontalAlignment !== Text.AlignLeft
                    implicitWidth: 1
                }
                ClockStatusText {
                    id: safetyStatusText
                    shown: root.wallpaperSafetyTriggered
                    statusIcon: "hide_image"
                    statusText: Translation.tr("Wallpaper safety enforced")
                }
                ClockStatusText {
                    id: lockStatusText
                    shown: GlobalStates.screenLocked && Config.options.lock.showLockedText
                    statusIcon: "lock"
                    statusText: Translation.tr("Locked")
                }
                Item {
                    Layout.fillWidth: root.textHorizontalAlignment !== Text.AlignRight
                    implicitWidth: 1
                }
            }
        }
    }

    component ClockStatusText: Row {
        id: statusTextRow
        property alias statusIcon: statusIconWidget.text
        property alias statusText: statusTextWidget.text
        property bool shown: true
        property color textColor: root.clockStyle === "cookie" ? Appearance.colors.colOnSecondaryContainer : root.colText
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
        spacing: 4
        MaterialSymbol {
            id: statusIconWidget
            anchors.verticalCenter: statusTextRow.verticalCenter
            iconSize: Appearance.font.pixelSize.huge
            color: statusTextRow.textColor
            style: Text.Raised
            styleColor: Appearance.colors.colShadow
        }
        ClockText {
            id: statusTextWidget
            color: statusTextRow.textColor
            horizontalAlignment: root.textHorizontalAlignment
            anchors.verticalCenter: statusTextRow.verticalCenter
            font {
                pixelSize: Appearance.font.pixelSize.large
                weight: Font.Normal
            }
            style: Text.Raised
            styleColor: Appearance.colors.colShadow
        }
    }
}
