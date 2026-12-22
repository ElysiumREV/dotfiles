pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
	property alias md3: jsonAdapter.md3

	FileView {
		id: colorsFile
		path: Quickshell.env("HOME") + "/.local/state/quickshell/generated/colors.json"
		watchChanges: true
		onFileChanged: reloadTimer.restart()

		JsonAdapter {
			id: jsonAdapter

			readonly property Md3 md3: Md3 {}
		}
	}

	Timer {
		id: reloadTimer
		interval: 150
		repeat: false
		onTriggered: colorsFile.reload()
	}

	component Md3: JsonObject {
		// Dark Material 3 fallback colors; Matugen values override these when present.
		property string background: "#141218"
		property string error: "#F2B8B5"
		property string error_container: "#93000A"
		property string inverse_on_surface: "#313033"
		property string inverse_primary: "#6750A4"
		property string inverse_surface: "#E6E0E9"
		property string on_background: "#E6E0E9"
		property string on_error: "#601410"
		property string on_error_container: "#F2B8B5"
		property string on_primary: "#381E72"
		property string on_primary_container: "#EADDFF"
		property string on_primary_fixed: "#21005D"
		property string on_primary_fixed_variant: "#4F378B"
		property string on_secondary: "#332D41"
		property string on_secondary_container: "#E8DEF8"
		property string on_secondary_fixed: "#1D192B"
		property string on_secondary_fixed_variant: "#4A4458"
		property string on_surface: "#E6E0E9"
		property string on_surface_variant: "#CAC4D0"
		property string on_tertiary: "#492532"
		property string on_tertiary_container: "#FFD8E4"
		property string on_tertiary_fixed: "#31111D"
		property string on_tertiary_fixed_variant: "#633B48"
		property string outline: "#938F99"
		property string outline_variant: "#49454F"
		property string primary: "#D0BCFF"
		property string primary_container: "#4F378B"
		property string primary_fixed: "#EADDFF"
		property string primary_fixed_dim: "#D0BCFF"
		property string scrim: "#000000"
		property string secondary: "#CCC2DC"
		property string secondary_container: "#4A4458"
		property string secondary_fixed: "#E8DEF8"
		property string secondary_fixed_dim: "#CCC2DC"
		property string shadow: "#000000"
		property string source_color: "#6750A4"
		property string green: "#a9d291"
		property string yellow: "#f0be6d"
		property string blue: "#b5c4ff"
		property string cyan: "#80d4d5"
		property string magenta: "#f7b1de"
		property string surface: "#141218"
		property string surface_bright: "#3B383E"
		property string surface_container: "#211F26"
		property string surface_container_high: "#2B2930"
		property string surface_container_highest: "#36343B"
		property string surface_container_low: "#1D1B20"
		property string surface_container_lowest: "#0F0D13"
		property string surface_dim: "#141218"
		property string surface_tint: "#D0BCFF"
		property string surface_variant: "#49454F"
		property string tertiary: "#EFB8C8"
		property string tertiary_container: "#633B48"
		property string tertiary_fixed: "#FFD8E4"
		property string tertiary_fixed_dim: "#EFB8C8"
	}
}
