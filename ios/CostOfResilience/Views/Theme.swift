import SwiftUI

/// Colors from the site's stylesheet.
extension Color {
    static let brandBackground = Color(red: 5 / 255, green: 9 / 255, blue: 21 / 255)
    static let brandCard = Color(red: 16 / 255, green: 23 / 255, blue: 52 / 255)
    static let brandMuted = Color(red: 142 / 255, green: 160 / 255, blue: 198 / 255)
    static let brandMint = Color(red: 127 / 255, green: 245 / 255, blue: 198 / 255)
    static let brandBlue = Color(red: 108 / 255, green: 155 / 255, blue: 1)
    /// Darker steps of mint and blue. The brand pair is too light for thin lines to read as equals.
    static let chartInfra = Color(red: 31 / 255, green: 174 / 255, blue: 127 / 255)
    static let chartDowntime = Color(red: 91 / 255, green: 140 / 255, blue: 245 / 255)
    static let brandWarn = Color(red: 1, green: 179 / 255, blue: 71 / 255)
}
