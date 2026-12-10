import SwiftUI

enum AppFontStyle: String, CaseIterable, Codable, Identifiable, Sendable {
    case rounded
    case highLegibility

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rounded: "Rounded (Warm)"
        case .highLegibility: "High-Legibility (Dyslexia-Friendly)"
        }
    }

    var subtitle: String {
        switch self {
        case .rounded: "Soft SF Pro Rounded geometry"
        case .highLegibility: "Increased letter spacing, line height & distinct digits"
        }
    }
}

private struct AppFontStyleEnvironmentKey: EnvironmentKey {
    static let defaultValue: AppFontStyle = .rounded
}

extension EnvironmentValues {
    var appFontStyle: AppFontStyle {
        get { self[AppFontStyleEnvironmentKey.self] }
        set { self[AppFontStyleEnvironmentKey.self] = newValue }
    }
}

struct StructTextModifier: ViewModifier {
    @Environment(\.appFontStyle) private var fontStyle
    let textStyle: Font.TextStyle
    let weight: Font.Weight
    let monospacedDigits: Bool

    func body(content: Content) -> some View {
        let base = content
            .font(.system(textStyle, design: fontStyle == .rounded ? .rounded : .default, weight: effectiveWeight))
            .tracking(fontStyle == .highLegibility ? 0.55 : 0)
            .lineSpacing(fontStyle == .highLegibility ? 4 : 1.5)

        if monospacedDigits || fontStyle == .highLegibility {
            base.monospacedDigit()
        } else {
            base
        }
    }

    private var effectiveWeight: Font.Weight {
        if fontStyle == .highLegibility && weight == .regular {
            return .medium
        }
        return weight
    }
}

extension View {
    func structText(
        _ style: Font.TextStyle = .body,
        weight: Font.Weight = .regular,
        monospacedDigits: Bool = false
    ) -> some View {
        modifier(StructTextModifier(textStyle: style, weight: weight, monospacedDigits: monospacedDigits))
    }
}
