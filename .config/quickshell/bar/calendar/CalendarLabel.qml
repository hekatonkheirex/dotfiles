import QtQuick
import "../../config"

Text {
  color: Colors.fgSurfaceVariant
  font.family: Config.monoFontFamily
  font.pixelSize: Config.dp(8)
  font.capitalization: Font.AllUppercase
  font.letterSpacing: 0.5
  font.features: ({ calt: 0 })
}
