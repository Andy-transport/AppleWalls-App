import SwiftUI
import UIKit

enum Theme {
    static let accent = Color(red: 0.96, green: 0.38, blue: 0.48)
    static let accentPurple = Color(red: 0.47, green: 0.36, blue: 0.95)
    static let background = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let surface = Color(uiColor: .tertiarySystemGroupedBackground)
    static let placeholder = Color(uiColor: .tertiarySystemFill)

    static let heroGradient = LinearGradient(
        colors: [
            Color(red: 0.16, green: 0.13, blue: 0.42),
            Color(red: 0.42, green: 0.22, blue: 0.62),
            Color(red: 0.95, green: 0.36, blue: 0.46)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardShadow = Color.black.opacity(0.12)
}

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            r = (int >> 16) & 0xFF
            g = (int >> 8) & 0xFF
            b = int & 0xFF
        default:
            r = 128; g = 128; b = 128
        }
        self.init(.sRGB,
                  red: Double(r) / 255.0,
                  green: Double(g) / 255.0,
                  blue: Double(b) / 255.0,
                  opacity: 1.0)
    }
}
