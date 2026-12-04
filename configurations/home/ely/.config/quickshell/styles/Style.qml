import QtQuick

// Contract of a visual style. Every token the interface reads through
// Config.Theme is declared here, with the Material values as defaults.
//
// The palette always comes from Matugen (injected as `md3` by Theme.qml,
// which avoids importing the parent directory: that would be circular).
// A style only decides how those colors are used, plus geometry, motion
// and fonts.
//
// Adding a style:
//   1. Create styles/<Name>.qml containing `Style { ... }` and override only
//      the tokens that differ from Material.
//   2. Register it in Theme.qml (`styles` map) under a lowercase id.
//   3. Set "theme": { "style": "<id>" } in settings.json.
//
// Adding a token: declare it here with the Material value and forward it
// in Theme.qml so modules can keep reading Config.Theme.<token>.
QtObject {
    // Human-readable name, shown in settings.
    property string displayName: "Material"

    // Matugen palette (Colors.md3), set by Theme.qml.
    required property var md3

    // Color roles mapped onto the Matugen palette
    property color colBg: md3.surface
    property color colFg: md3.on_surface
    property color colText: md3.on_surface
    property color colTextSec: md3.on_surface_variant
    property color colMuted: md3.outline
    property color colDisabled: md3.outline_variant
    property color colHighlight: md3.primary
    property color colOnHighlight: md3.on_primary
    property color colHighlightContainer: md3.primary_container
    property color colOnHighlightContainer: md3.on_primary_container
    property color colBlue: md3.secondary
    property color colYellow: md3.tertiary
    property color colRed: md3.error
    property color colGreen: md3.secondary
    property color colBatteryCritical: md3.error
    property color colOsdBg: md3.surface_container_high
    property color colOsdMuted: md3.outline
    property color colOsdBorder: md3.outline_variant
    property color colBorder: md3.outline

    // Semantic surfaces (visual hierarchy between panels and cards)
    property color colPanel: md3.surface_container_low
    property color colSurface: md3.surface_container
    property color colSurfaceRaised: md3.surface_container_high
    property color colBorderSubtle: md3.outline_variant

    // Fonts. Material 3 Expressive typeface (variable: weight, width,
    // optical size and roundness axes); monospace stays for terminals/editors.
    property string fontFamily: "Google Sans Flex"
    // Accent font for a few spots (clock, panel titles); same as fontFamily here.
    property string fontFamilyDisplay: fontFamily
    // Base weight of every text that does not set its own (font.bold/weight).
    property int fontWeight: Font.Normal
    // Emphasis (titles, values, selected items). M3 emphasizes with Medium,
    // not Bold: with Google Sans, Bold reads heavy at UI sizes.
    property int fontWeightStrong: Font.Medium
    // Icon set: "material" (Material Symbols) or "nerd" (Nerd Font glyphs, see Icons.qml)
    property string iconStyle: "material"
    // Selected list row: "container" (M3: secondary_container, text in
    // on_secondary_container), "layer" (translucent accent) or "invert"
    // (solid accent, text in on_primary)
    property string selectionStyle: "container"
    property int fontSizeCaption: 11
    property int fontSizeSmall: 12
    property int fontSize: 14
    // M3 type scale: label small 11, body small 12, body medium 14,
    // title large 22 (panel titles and big values)
    property int fontSizeLarge: 22
    // Variable-font axes for display text (titles, clock): Google Sans Flex
    // at full roundness, the M3 Expressive look. Fonts without the axis
    // ignore it.
    property var fontAxesDisplay: ({ "ROND": 100 })
    // Search/text field fill: "container" (M3 surface_container_high) or
    // "layer" (translucent on_surface_variant)
    property string fieldStyle: "container"

    // Spacing, corners and interactive states
    property int spaceXs: 4
    property int spaceSm: 8
    property int spaceMd: 12
    property int spaceLg: 16
    // Corners follow the M3 shape scale: 4/8/12/16/20/28, plus "full" (pill)
    property int radiusSmall: 8
    property int radiusControl: 8
    property int radiusCard: 12
    property int radiusPanel: 16
    // Floating launchers/choosers, OSD cards and search fields
    property int radiusFloating: 28
    property int radiusOsd: 20
    // Pill: Qt clamps a radius to half the item's height
    property int radiusField: 999
    // Multiplier for one-off radii and pill/circle shapes (Theme.scaledRadius)
    property real radiusScale: 1.0
    // Outline of panels, popups and cards (not focus rings)
    property int borderWidth: 1
    // M3 filled cards: tone alone separates them from the panel, no outline
    property real cardOutlineOpacity: 0
    // Soft shadow under full-screen floating surfaces (launcher, choosers,
    // logout): M3 elevation instead of relying on the outline alone
    property bool surfaceShadow: true
    property int iconSizeXs: 16
    property int iconSizeSm: 18
    property int iconSizeMd: 20
    property int iconSizeLg: 22
    property int iconSizeXl: 24
    property int iconSizeHero: 32
    property int controlMinSize: 32
    // Buttons (M3 Expressive): pill at rest, corners tighten to
    // radiusButtonPressed while pressed (shape morph). Off: buttons use their
    // own radius tokens, as in the terminal style.
    property bool buttonPill: true
    property int radiusButtonPressed: 8
    // Ink ripple from the press point on buttons (Material touch feedback)
    property bool pressRipple: true
    // Active/selected icons switch to the filled Material Symbols glyph
    property bool iconFillActive: true
    property real stateHoverOpacity: 0.10
    property real stateSelectedOpacity: 0.18

    // Motion (inspired by end-4: expressive spatial curves, asymmetric enter/exit)
    property int motionFast: 200
    property int motionDefault: 350
    property int motionEnter: 400
    property int motionExit: 200
    property list<real> curveSpatialFast: [0.42, 1.67, 0.21, 0.90, 1, 1]
    property list<real> curveSpatialDefault: [0.38, 1.21, 0.22, 1.00, 1, 1]
    property list<real> curveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1]
    property list<real> curveEnter: [0.05, 0.70, 0.10, 1.00, 1, 1]
    property list<real> curveExit: [0.30, 0.00, 0.80, 0.15, 1, 1]

    // Bar and modules
    property int barInset: 0
    property int barHeight: 40
    property int barCompactWidthThreshold: 1200
    property int barMinimalWidthThreshold: 1000
    property int barRadius: 0
    property int barContentMargin: 8
    property int screenRadius: 10
    property int moduleHeight: 40
    property int moduleSpacing: 8
    property int moduleInnerSpacing: 4
    property int moduleTightSpacing: 3
    property int mediaMaxWidth: 350
    property int moduleGroupHeight: 32
    property int moduleGroupRadius: moduleGroupHeight / 2
    // Active workspace marker: "fill" (shape behind the icon) or "underline"
    property string workspaceIndicator: "fill"
    // Subtle shape behind workspaces that have windows
    property bool workspaceOccupiedBackground: true
    // CPU/memory in the bar: "ring" (icon inside a usage ring) or "text" (CPU 15%)
    property string systemStatusStyle: "ring"

    // Tray
    property int trayItemSize: 18
    property int trayHoverPadding: 8
    property int trayHoverRadius: 999
    property int trayIconSourceSize: 32

    // OSD
    property int osdWidth: 310
    property int osdHeight: 78
    property int osdSpacing: 12
    property int osdIconSize: 22
    property int osdBarHeight: 8
    property int osdBarRadius: 4
    property int osdBorderWidth: 1
}
