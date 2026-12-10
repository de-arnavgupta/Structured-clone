import SwiftUI
import UIKit

enum StructTheme {
    static let paperCanvas = dynamicColor(lightHex: "FBF8F3", darkHex: "171513")
    static let elevatedSurface = dynamicColor(lightHex: "FFFFFF", darkHex: "24201C")
    static let secondarySurface = dynamicColor(lightHex: "F3EEE6", darkHex: "2D2823")
    static let inkPrimary = dynamicColor(lightHex: "2B2825", darkHex: "F4EFE8")
    static let inkSecondary = dynamicColor(lightHex: "7B746B", darkHex: "A1998E")
    static let inkTertiary = dynamicColor(lightHex: "A8A095", darkHex: "766F66")
    static let spineLine = dynamicColor(lightHex: "E4DDD3", darkHex: "38332D")
    static let liveIndicator = dynamicColor(lightHex: "E66F5C", darkHex: "F07C6A")
    static let energyRecharge = dynamicColor(lightHex: "5BA37A", darkHex: "6EC090")
    static let energyNeutral = dynamicColor(lightHex: "8B8379", darkHex: "A89F94")
    static let destructiveRed = dynamicColor(lightHex: "D9534F", darkHex: "F16A65")

    static let cardCornerRadius: CGFloat = 20
    static let pillCornerRadius: CGFloat = 14
    static let spineLeadingPadding: CGFloat = 68

    private static func dynamicColor(lightHex: String, darkHex: String) -> Color {
        Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(hex: darkHex) : UIColor(hex: lightHex)
        })
    }
}

enum TaskPaletteColor: String, CaseIterable, Codable, Identifiable, Sendable {
    case coral
    case peach
    case butter
    case sage
    case sky
    case lavender
    case clay
    case plum

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .coral: "Coral Rose"
        case .peach: "Soft Peach"
        case .butter: "Butter Amber"
        case .sage: "Sage Mint"
        case .sky: "Sky Cerulean"
        case .lavender: "Dusty Lilac"
        case .clay: "Warm Clay"
        case .plum: "Muted Plum"
        }
    }

    var hexString: String {
        switch self {
        case .coral: "E67A6E"
        case .peach: "EA9A6D"
        case .butter: "DFB054"
        case .sage: "6EA986"
        case .sky: "639CD1"
        case .lavender: "9386CF"
        case .clay: "B68E71"
        case .plum: "B974A4"
        }
    }

    var baseColor: Color {
        Color(hex: hexString)
    }
}

struct TaskColorStyle: Sendable {
    let hex: String

    init(token: String) {
        if let palette = TaskPaletteColor(rawValue: token) {
            self.hex = palette.hexString
        } else {
            self.hex = token.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        }
    }

    var badgeColor: Color {
        Color(hex: hex)
    }

    func cardBackground(colorScheme: ColorScheme, isCompleted: Bool) -> Color {
        let baseAlpha: Double = colorScheme == .dark ? 0.22 : 0.16
        return badgeColor.opacity(isCompleted ? baseAlpha * 0.55 : baseAlpha)
    }

    func cardBorder(colorScheme: ColorScheme, isCompleted: Bool) -> Color {
        let baseAlpha: Double = colorScheme == .dark ? 0.34 : 0.25
        return badgeColor.opacity(isCompleted ? baseAlpha * 0.45 : baseAlpha)
    }
}

extension Color {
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

    func toHexString() -> String {
        let uiColor = UIColor(self)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        uiColor.getRed(&r, green: &g, blue: &b, alpha: &a)
        let ri = max(0, min(255, Int(round(r * 255))))
        let gi = max(0, min(255, Int(round(g * 255))))
        let bi = max(0, min(255, Int(round(b * 255))))
        return String(format: "%02X%02X%02X", ri, gi, bi)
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
