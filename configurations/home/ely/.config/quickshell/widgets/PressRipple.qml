import QtQuick
import QtQuick.Controls.Material.impl as MaterialImpl
import ".." as Config

// Material ink ripple for a button. Declare it inside the button's background
// Rectangle: it fills the background, clips to its (possibly animating)
// radius and spreads from the press point of `control`.
// Styles with pressRipple off (terminal) never draw it.
MaterialImpl.Ripple {
    required property Item control

    anchors.fill: parent
    visible: Config.Theme.pressRipple
    clipRadius: parent.radius
    anchor: control
    pressed: control.down ?? control.pressed ?? false
    // `active` also paints a flat state layer while pressed (M3 pressed state)
    active: pressed
    color: Config.Theme.alpha(Config.Theme.colFg, 0.12)
}
