pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell.Io

import qs.modules.ii.background.widgets.clock.dateIndicator
import qs.modules.ii.background.widgets.clock.minuteMarks
import "../../../../common/widgets/shapes/shapes/rounded-polygon.js" as RoundedPolygon
import "../../../../common/widgets/shapes/shapes/corner-rounding.js" as CornerRounding
import "../../../../common/widgets/shapes/material-shapes.js" as MaterialShapes
import "../../../../common/widgets/shapes/geometry/offset.js" as Offset

Item {
    id: root

    readonly property string clockStyle: Config.options.background.widgets.clock.style

    property real implicitSize: 230

    required property Item wallpaperItem
    property real originX: 0
    property real originY: 0
    property bool blurWidgets: Config.options.background.widgets.blurWidgets

    property color colShadow: Appearance.colors.colShadow
    property color colBackground: Appearance.colors.colPrimaryContainer
    property color colOnBackground: ColorUtils.mix(Appearance.colors.colSecondary, Appearance.colors.colPrimaryContainer, 0.15)
    property color colBackgroundInfo: ColorUtils.mix(Appearance.colors.colPrimary, Appearance.colors.colPrimaryContainer, 0.55)
    property color colHourHand: Appearance.colors.colPrimary
    property color colMinuteHand: Appearance.colors.colTertiary
    property color colSecondHand: Appearance.colors.colPrimary

    readonly property list<string> clockNumbers: DateTime.time.split(/[: ]/)
    readonly property int clockHour: parseInt(clockNumbers[0]) % 12
    readonly property int clockMinute: DateTime.clock.minutes
    readonly property int clockSecond: DateTime.clock.seconds

    implicitWidth: implicitSize
    implicitHeight: implicitSize

    // niri: вместо копии обоев размытие делает композитор (ext-background-effect).
    // Регион размытия приближается горизонтальными полосами по контуру печеньки.
    // На экране блокировки регистрация полос бесполезна — поверхность блокировки
    // не может использовать BackgroundEffect панели фона.
    property bool forceNoNiriBlur: false
    readonly property bool niriBlur: WM.compositor === "niri" && root.blurWidgets
        && !forceNoNiriBlur
        && !Config.options.background.widgets.clock.cookie.constantlyRotate
    readonly property real niriTintOpacity: 1 - (Config.options.background.widgets.transparency ?? 0.45)
    readonly property int niriCookieStripCount: 256
    readonly property int niriCookieSampleSteps: 1024
    // niri's blur region is made of integer logical-pixel rectangles, so its
    // boundary is stair-stepped. Keep the region slightly inside the cookie so
    // the stair-steps stay hidden under the smooth tint shape; the remaining
    // 1-2 px rim is too thin to read as an outline.
    readonly property real niriBlurInset: 1.2

    readonly property var niriCookieContour: {
        const size = root.implicitSize
        const cx = root.width / 2
        const cy = root.height / 2
        const sides = Math.max(1, Math.round(Config.options.background.widgets.clock.cookie.sides || 12))
        const points = []

        if (root.useSineCookie) {
            const amplitude = size / 50
            const steps = root.niriCookieSampleSteps
            for (let i = 0; i < steps; i++) {
                const angle = i / steps * Math.PI * 2
                const r = size / 2 - amplitude + Math.sin(angle * sides + Math.PI / 2) * amplitude
                points.push({ x: cx + Math.cos(angle) * r, y: cy + Math.sin(angle) * r })
            }
        } else {
            let polygon
            switch (sides) {
            case 0:
            case 1:
                polygon = MaterialShapes.getCircle()
                break
            case 4:
                polygon = MaterialShapes.getCookie4Sided()
                break
            case 6:
                polygon = MaterialShapes.getCookie6Sided()
                break
            case 7:
                polygon = MaterialShapes.getCookie7Sided()
                break
            case 9:
                polygon = MaterialShapes.getCookie9Sided()
                break
            case 12:
                polygon = MaterialShapes.getCookie12Sided()
                break
            default:
                polygon = RoundedPolygon.RoundedPolygon.star(
                    sides, 1, 0.8,
                    new CornerRounding.CornerRounding((sides < 17 ? 1.5 : 1.1) / Math.max(sides, 1))
                ).transformed((x, y) => MaterialShapes.rotate30.map(new Offset.Offset(x, y))).normalized()
            }

            const perCubic = 8
            for (let c = 0; c < polygon.cubics.length; c++) {
                const cubic = polygon.cubics[c]
                for (let i = 0; i < perCubic; i++) {
                    const p = cubic.pointOnCurve(i / perCubic)
                    points.push({ x: p.x * root.width, y: p.y * root.height })
                }
            }
        }

        const scale = Math.max(0, 1 - (2 * root.niriBlurInset) / size)
        for (let i = 0; i < points.length; i++) {
            points[i] = {
                x: cx + (points[i].x - cx) * scale,
                y: cy + (points[i].y - cy) * scale
            }
        }

        return points
    }

    function niriStripIntervals(index) {
        const stripHeight = root.height / root.niriCookieStripCount
        const y = (index + 0.5) * stripHeight
        const contour = root.niriCookieContour
        const xs = []

        for (let i = 0; i < contour.length; i++) {
            const a = contour[i]
            const b = contour[(i + 1) % contour.length]
            const ay = a.y
            const by = b.y
            if ((ay <= y && by > y) || (by <= y && ay > y)) {
                const t = (y - ay) / (by - ay)
                xs.push(a.x + (b.x - a.x) * t)
            }
        }

        xs.sort((a, b) => a - b)

        const intervals = []
        for (let i = 0; i + 1 < xs.length; i += 2) {
            const left = Math.max(0, xs[i])
            const right = Math.min(root.width, xs[i + 1])
            if (right - left > 0.5)
                intervals.push({ x: left, width: right - left })
        }
        return intervals
    }

    readonly property var niriCookieIntervals: {
        const stripHeight = root.height / root.niriCookieStripCount
        const result = []
        for (let i = 0; i < root.niriCookieStripCount; i++) {
            const intervals = root.niriStripIntervals(i)
            for (let j = 0; j < intervals.length; j++) {
                result.push({
                    x: intervals[j].x,
                    y: i * stripHeight,
                    width: intervals[j].width,
                    height: stripHeight + 0.5
                })
            }
        }
        return result
    }

    Connections {
        target: root
        function onOriginXChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onOriginYChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onXChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onYChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onWidthChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onHeightChanged() { if (root.niriBlur) WidgetBlur.poke() }
        function onNiriCookieContourChanged() { if (root.niriBlur) WidgetBlur.poke() }
    }

    function applyStyle(sides, dialStyle, hourHandStyle, minuteHandStyle, secondHandStyle, dateStyle) {
        Config.options.background.widgets.clock.cookie.sides = sides
        Config.options.background.widgets.clock.cookie.dialNumberStyle = dialStyle
        Config.options.background.widgets.clock.cookie.hourHandStyle = hourHandStyle
        Config.options.background.widgets.clock.cookie.minuteHandStyle = minuteHandStyle
        Config.options.background.widgets.clock.cookie.secondHandStyle = secondHandStyle
        Config.options.background.widgets.clock.cookie.dateStyle = dateStyle
    }

    function setClockPreset(category) {
        if (!Config.options.background.widgets.clock.cookie.aiStyling) return;
        if (category === "") return;
        print("[Cookie clock] Setting clock preset for category: " + category)
        // "abstract", "anime", "city", "minimalist", "landscape", "plants", "person", "space"
        if (category == "abstract") {
            applyStyle(9, "none", "fill", "medium", "dot", "bubble")
        } else if (category == "anime") {
            applyStyle(7, "none", "fill", "bold", "dot", "bubble")
        } else if (category == "city" || category == "space") {
            applyStyle(23, "full", "hollow", "thin", "classic", "bubble")
        } else if (category == "minimalist") {
            applyStyle(6, "none", "fill", "bold", "dot", "hide")
        } else if (category == "landscape") {
            applyStyle(14, "full", "hollow", "medium", "classic", "bubble")
        } else if (category == "plants") {
            applyStyle(9, "dots", "fill", "bold", "dot", "border")
        } else if (category == "person") {
            applyStyle(14, "full", "classic", "classic", "classic", "rect")
        }
    }

    FileView {
        id: categoryFileView
        path: Config.ready ? Directories.generatedWallpaperCategoryPath : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            root.setClockPreset(categoryFileView.text().trim())
        }
        onLoadFailed: (error) => {}
    }

    property bool useSineCookie: Config.options.background.widgets.clock.cookie.useSineCookie
    Item {
        id: cookieContainer
        anchors.fill: parent

        RotationAnimation on rotation {
            running: Config.options.background.widgets.clock.cookie.constantlyRotate
            duration: 30000
            easing.type: Easing.Linear
            loops: Animation.Infinite
            from: 360
            to: 0
        }

        StyledDropShadow {
            target: cookieShapes
            visible: !root.blurWidgets && Config.options.background.widgets.shadow
        }

        Item {
            id: cookieShapes
            anchors.fill: parent

            Loader {
                id: sineCookieLoader
                anchors.fill: parent
                z: 0
                visible: root.niriBlur || !root.blurWidgets
                opacity: root.niriBlur ? root.niriTintOpacity : 1
                active: root.useSineCookie
                sourceComponent: SineCookie {
                    implicitSize: root.implicitSize
                    sides: Config.options.background.widgets.clock.cookie.sides
                    color: root.niriBlur ? Appearance.colors.colLayer1 : root.colBackground
                }
            }
            Loader {
                id: roundedPolygonCookieLoader
                anchors.fill: parent
                z: 0
                visible: root.niriBlur || !root.blurWidgets
                opacity: root.niriBlur ? root.niriTintOpacity : 1
                active: !root.useSineCookie
                sourceComponent: MaterialCookie {
                    implicitSize: root.implicitSize
                    sides: Config.options.background.widgets.clock.cookie.sides
                    color: root.niriBlur ? Appearance.colors.colLayer1 : root.colBackground
                }
            }
        }

        // Blurred wallpaper, masked by the cookie shape
        Loader {
            anchors.fill: parent
            active: !root.niriBlur
            sourceComponent: Item {
                anchors.fill: parent

                FastBlurred {
                    id: cookieBlur
                    anchors.fill: parent
                    blurSource: root.wallpaperItem
                    cardRadius: 0
                    tint: Appearance.colors.colLayer1
                    tintOpacity: root.niriTintOpacity
                    trackX: root.originX + root.x
                    trackY: root.originY + root.y
                    visible: false
                }
                OpacityMask {
                    anchors.fill: parent
                    source: cookieBlur
                    maskSource: root.useSineCookie ? sineCookieLoader.item : roundedPolygonCookieLoader.item
                    z: 0
                    visible: root.blurWidgets
                }
            }
        }
    }

    // Невидимые полосы задают точный контур печеньки для размытия композитора niri.
    // На каждой строке берём все интервалы внутри контура, чтобы размытие не
    // перекрывало впадины между лепестками.
    Repeater {
        model: root.niriCookieIntervals

        delegate: Item {
            id: cookieStrip
            required property var modelData

            property bool niriBlur: root.niriBlur
            property real radius: 0

            x: modelData.x
            y: modelData.y
            width: modelData.width
            height: modelData.height

            enabled: false
            visible: root.niriBlur

            Component.onCompleted: if (root.niriBlur) WidgetBlur.register(cookieStrip)
            Component.onDestruction: WidgetBlur.unregister(cookieStrip)
            onNiriBlurChanged: {
                if (niriBlur) WidgetBlur.register(cookieStrip)
                else WidgetBlur.unregister(cookieStrip)
            }
        }
    }

    // Hour/minutes numbers/dots/lines
    MinuteMarks {
        anchors.fill: parent
        color: root.colOnBackground
    }

    // Stupid extra hour marks in the middle
    FadeLoader {
        id: hourMarksLoader
        anchors.centerIn: parent
        shown: Config.options.background.widgets.clock.cookie.hourMarks
        sourceComponent: HourMarks {
            implicitSize: 135 * (1.75 - 0.75 * hourMarksLoader.opacity)
            color: root.colOnBackground
            colOnBackground: ColorUtils.mix(root.colBackgroundInfo, root.colOnBackground, 0.5)
        }
    }

    // Number column in the middle
    FadeLoader {
        id: timeColumnLoader
        anchors.centerIn: parent
        shown: Config.options.background.widgets.clock.cookie.timeIndicators
        scale: 1.4 - 0.4 * timeColumnLoader.shown
        Behavior on scale {
            animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
        }

        sourceComponent: TimeColumn {
            color: root.colBackgroundInfo
        }
    }

    // Minute hand
    FadeLoader {
        anchors.fill: parent
        z: 1
        shown: Config.options.background.widgets.clock.cookie.minuteHandStyle !== "hide"
        sourceComponent: MinuteHand {
            anchors.fill: parent
            clockMinute: root.clockMinute
            style: Config.options.background.widgets.clock.cookie.minuteHandStyle
            color: root.colMinuteHand
        }
    }

    // Hour hand
    FadeLoader {
        anchors.fill: parent
        z: item?.style === "hollow" ? 0 : 2
        shown: Config.options.background.widgets.clock.cookie.hourHandStyle !== "hide"
        sourceComponent: HourHand {
            clockHour: root.clockHour
            clockMinute: root.clockMinute
            style: Config.options.background.widgets.clock.cookie.hourHandStyle
            color: root.colHourHand
        }
    }

    // Second hand
    FadeLoader {
        id: secondHandLoader
        z: (Config.options.background.widgets.clock.cookie.secondHandStyle === "line") ? 2 : 3
        shown: Config.options.time.secondPrecision && Config.options.background.widgets.clock.cookie.secondHandStyle !== "hide"
        anchors.fill: parent
        sourceComponent: SecondHand {
            id: secondHand
            clockSecond: root.clockSecond
            style: Config.options.background.widgets.clock.cookie.secondHandStyle
            color: root.colSecondHand
        }
    }

    // Center dot
    FadeLoader {
        z: 4
        anchors.centerIn: parent
        shown: Config.options.background.widgets.clock.cookie.minuteHandStyle !== "bold"
        sourceComponent: Rectangle {
            color: Config.options.background.widgets.clock.cookie.minuteHandStyle === "medium" ? root.colBackground : root.colMinuteHand
            implicitWidth: 6
            implicitHeight: implicitWidth
            radius: width / 2
        }
    }

    // Date
    FadeLoader {
        anchors.fill: parent
        shown: Config.options.background.widgets.clock.cookie.dateStyle !== "hide"

        sourceComponent: DateIndicator {
            color: root.colBackgroundInfo
            style: Config.options.background.widgets.clock.cookie.dateStyle
        }
    }
}