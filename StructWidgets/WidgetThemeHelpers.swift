import SwiftUI
import UIKit

enum WidgetTheme {
    static let paperCanvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: "171513") : UIColor(hex: "FBF8F3")
    })
    static let inkPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: "F4EFE8") : UIColor(hex: "2B2825")
    })
    static let inkSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark ? UIColor(hex: "A1998E") : UIColor(hex: "7B746B")
    })

    static func badgeColor(for token: String) -> Color {
        switch token {
        case "coral": Color(hex: "E67A6E")
        case "peach": Color(hex: "EA9A6D")
        case "butter": Color(hex: "DFB054")
        case "sage": Color(hex: "6EA986")
        case "sky": Color(hex: "639CD1")
        case "lavender": Color(hex: "9386CF")
        case "clay": Color(hex: "B68E71")
        case "plum": Color(hex: "B974A4")
        default: Color(hex: token)
        }
    }

    static func formatTime(minute: Int) -> String {
        let clamped = max(0, min(1439, minute))
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = clamped / 60
        comps.minute = clamped % 60
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func formatDuration(minutes: Int) -> String {
        let total = max(1, minutes)
        let hours = total / 60
        let mins = total % 60
        if hours > 0 && mins > 0 { return "\(hours)h \(mins)m" }
        if hours > 0 { return "\(hours)h" }
        return "\(mins)m"
    }
}

private extension Color {
    init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r, g, b: Double
        if clean.count == 6 {
            r = Double((int >> 16) & 0xFF) / 255.0
            g = Double((int >> 8) & 0xFF) / 255.0
            b = Double(int & 0xFF) / 255.0
        } else {
            r = 0.90; g = 0.48; b = 0.43
        }
        self.init(.sRGB, red: r, green: g, blue: b, opacity: 1.0)
    }
}

private extension UIColor {
    convenience init(hex: String) {
        let clean = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: clean).scanHexInt64(&int)
        let r = CGFloat((int >> 16) & 0xFF) / 255.0
        let g = CGFloat((int >> 8) & 0xFF) / 255.0
        let b = CGFloat(int & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b, alpha: 1.0)
    }
}
