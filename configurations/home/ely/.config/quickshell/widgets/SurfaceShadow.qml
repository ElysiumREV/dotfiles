import QtQuick
import QtQuick.Effects
import ".." as Config

// Elevation shadow for a floating surface (M3 elevation level 3: dialogs,
// launchers). Declare it as a child of the surface: z -1 draws it behind the
// parent, and it inherits the parent's opacity and scale animations.
// The surface must not clip, and its window needs room around it (full-screen
// overlays do; content-sized popups don't, so they keep only the outline).
RectangularShadow {
    anchors.fill: parent
    z: -1
    visible: Config.Theme.surfaceShadow
    radius: parent.radius
    offset.y: Math.max(2, Math.round(Config.Theme.shadowBlur * 0.22))
    blur: Config.Theme.shadowBlur
    spread: 0
    color: Qt.rgba(0, 0, 0, 0.45)
    cached: true
}
