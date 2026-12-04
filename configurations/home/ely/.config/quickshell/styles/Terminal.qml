// TUI-like: square corners, thicker borders, Iosevka Term everywhere
// (Departure Mono as the accent font) and short motion without overshoot.
// Only the tokens that differ from Style.qml (Material).
import QtQuick

Style {
    displayName: "Terminal"

    // Fonts
    fontFamily: "IosevkaTerm Nerd Font"
    fontFamilyDisplay: "Departure Mono"
    // Semi-bold everywhere and one step larger (Iosevka is narrow)
    fontWeight: Font.DemiBold
    // Same emphasis the bold flag gave before the token existed
    fontWeightStrong: Font.Bold
    // Nerd Font glyphs instead of the rounded Material Symbols
    iconStyle: "nerd"
    // fzf-like selected rows: solid accent background, text in on_primary
    selectionStyle: "invert"
    fontSizeCaption: 12
    fontSizeSmall: 13
    fontSize: 15
    fontSizeLarge: 20
    fontAxesDisplay: ({})
    // Translucent wash, as before the token existed
    fieldStyle: "layer"

    // Square everything
    radiusSmall: 0
    radiusControl: 0
    radiusCard: 0
    radiusPanel: 0
    screenRadius: 0
    moduleGroupRadius: 0
    // A filled square behind the icon reads as a heavy block; a line under
    // the active workspace is the tmux/btop way
    workspaceIndicator: "underline"
    // Just the app icon, no shape behind it
    workspaceOccupiedBackground: false
    // htop-like "CPU 15%  MEM 59%" instead of icons in rings
    systemStatusStyle: "text"
    trayHoverRadius: 0
    // Square buttons, no ink, outline icons: the TUI has no touch feedback
    buttonPill: false
    radiusButtonPressed: 0
    pressRipple: false
    iconFillActive: false
    osdBarRadius: 0
    osdBorderWidth: 2
    radiusFloating: 0
    radiusOsd: 0
    radiusField: 0
    radiusScale: 0
    borderWidth: 2
    cardOutlineOpacity: 0.9
    // Flat: no elevation, the 2px outline does the separation
    surfaceShadow: false

    // Flatter surfaces: panels blend with the background, cards keep one
    // tonal step and rely on a strong outline instead of elevation
    colPanel: md3.surface
    colSurface: md3.surface_container_low
    colSurfaceRaised: md3.surface_container

    // Fast and plain: ~100ms, ease-out only (no curve value above 1 = no overshoot)
    motionFast: 80
    motionDefault: 120
    motionEnter: 120
    motionExit: 80
    curveSpatialFast: [0.20, 0.00, 0.00, 1.00, 1, 1]
    curveSpatialDefault: [0.20, 0.00, 0.00, 1.00, 1, 1]
    curveEffects: [0.20, 0.00, 0.00, 1.00, 1, 1]
    curveEnter: [0.00, 0.00, 0.20, 1.00, 1, 1]
    curveExit: [0.40, 0.00, 1.00, 1.00, 1, 1]
}
