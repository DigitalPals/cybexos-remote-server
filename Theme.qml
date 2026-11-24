pragma Singleton
import QtQuick
import qs.Commons as Commons

// The design tokens this plugin's views were written against, derived from
// the public `qs.Commons` palette and style. It mirrors the names Cybex OS's
// own widgets use, so the views stay readable, but only reaches the shell
// through `qs.Commons`: the host's private Theme is not a plugin API.
QtObject {
    id: root

    // ---- host-supplied -----------------------------------------------------
    // The widget binds this from its bar facade (foregroundAnimationEnabled).
    property bool reducedMotion: false
    // Focus rings are for keyboard use. The dashboard turns this on when a
    // key moves focus and off when the panel opens again.
    property bool keyboardModality: false

    // ---- tone ----------------------------------------------------------------
    readonly property color base: Commons.Color.background
    readonly property bool dark: (0.2126 * base.r + 0.7152 * base.g + 0.0722 * base.b) < 0.5
    readonly property color ink: Commons.Color.foreground
    function inkAlpha(alpha) {
        return Qt.rgba(ink.r, ink.g, ink.b, alpha);
    }

    // ---- text ladder -----------------------------------------------------------
    readonly property color textHi: ink
    readonly property color textMid: inkAlpha(0.86)
    readonly property color textLow: inkAlpha(0.76)
    readonly property color textDim: inkAlpha(0.68)
    readonly property color textFaint: inkAlpha(0.6)
    readonly property color icon: inkAlpha(0.82)

    // ---- bar -----------------------------------------------------------------
    readonly property color barTextHi: Commons.Color.bar.text
    readonly property color barTextLow: Qt.rgba(barTextHi.r, barTextHi.g, barTextHi.b, 0.74)
    readonly property color barTextFaint: Qt.rgba(barTextHi.r, barTextHi.g, barTextHi.b, 0.55)
    readonly property color barSurface: Commons.Color.panelBackground
    readonly property color barRedText: red
    readonly property color barAmber: amber
    readonly property int barIconSize: scaled(15)

    // ---- surfaces --------------------------------------------------------------
    readonly property color panelSurface: Commons.Color.panelBackground
    readonly property color chip: dark ? Qt.rgba(1, 1, 1, 0.08) : inkAlpha(0.07)
    readonly property color chipHover: dark ? Qt.rgba(1, 1, 1, 0.16) : inkAlpha(0.13)
    readonly property color hoverFill: chip
    readonly property color hairline: dark ? Qt.rgba(1, 1, 1, 0.13) : inkAlpha(0.13)
    readonly property color hairlineSoft: dark ? Qt.rgba(1, 1, 1, 0.05) : inkAlpha(0.06)

    // ---- accent and status ----------------------------------------------------
    readonly property color accent: Commons.Color.accent
    readonly property color accentText: accent
    readonly property color accentHover: Qt.lighter(accent, 1.25)
    readonly property color focusRing: accent
    readonly property color red: Commons.Color.urgent
    readonly property color redText: Commons.Color.urgent
    readonly property color redBgSoft: Qt.rgba(red.r, red.g, red.b, 0.10)
    readonly property color redBorder: Qt.rgba(red.r, red.g, red.b, 0.38)
    readonly property color amber: dark ? "#ffc26e" : "#9a6418"
    readonly property color amberBgSoft: Qt.rgba(amber.r, amber.g, amber.b, dark ? 0.09 : 0.08)
    readonly property color amberBorder: Qt.rgba(amber.r, amber.g, amber.b, dark ? 0.38 : 0.35)
    readonly property color ok: dark ? "#63d68c" : "#1a8a4c"
    readonly property color okBgSoft: Qt.rgba(ok.r, ok.g, ok.b, dark ? 0.10 : 0.08)

    // ---- type --------------------------------------------------------------------
    readonly property var typography: Commons.Style.typography
    readonly property string fontMenu: Commons.Style.font.family
    readonly property string fontNumeric: Commons.Style.font.family
    readonly property string fontLabel: Commons.Style.font.family
    readonly property string fontMono: "monospace"
    readonly property int weightMedium: 500
    readonly property int weightSemibold: 600
    readonly property var tabularNumberFeatures: ({ "tnum": 1 })
    readonly property real proseLineHeight: 1.3

    // ---- geometry ----------------------------------------------------------------
    function scaled(value) {
        return Commons.Style.space(value);
    }
    function focusWidth(focused) {
        return focused && keyboardModality ? 2 : 0;
    }
    readonly property int chipRadius: Math.min(7, Commons.Style.cornerRadius)
    readonly property int panelRadius: Commons.Style.cornerRadius
    readonly property int surfaceBorderWidth: 0
    readonly property int panelPadding: scaled(14)
    readonly property int panelSectionSpacing: scaled(16)
    readonly property int panelFooterHeight: scaled(30)
    readonly property int sectionHeaderHeight: scaled(22)
    readonly property int settingsContentSpacing: scaled(8)
    readonly property int listRowHeight: scaled(34)
    readonly property int inlineActionHeight: scaled(32)
    readonly property int controlSpacing: scaled(8)
    readonly property int iconTextSpacing: scaled(6)
    readonly property int iconTiny: scaled(11)
    readonly property int iconSmall: scaled(13)
    readonly property int iconMedium: scaled(16)
    readonly property int iconLarge: scaled(20)

    // ---- motion ------------------------------------------------------------------
    readonly property int chipFadeDuration: reducedMotion ? 0 : 160
    readonly property int pressDuration: reducedMotion ? 0 : 180
    readonly property int expandDuration: reducedMotion ? 0 : 280
    readonly property real stateHoverOpacity: 0.08
    readonly property real statePressedOpacity: 0.12
    readonly property var springCurve: [0.32, 1.15, 0.3, 1.0, 1.0, 1.0]

    // ---- icons ---------------------------------------------------------------------
    // The Tabler outline subset Cybex OS ships, bundled so the plugin does not
    // depend on the shell having loaded it.
    readonly property FontLoader iconFont: FontLoader {
        source: Qt.resolvedUrl("assets/tabler/outline.ttf")
    }
    readonly property bool iconsReady: iconFont.status === FontLoader.Ready
}
