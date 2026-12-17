import SwiftUI

/// Tailwind tokens used by the BoostUp GH web app (smm-panel/frontend).
public enum Web {
    // Gray
    public static let white = Color.white
    public static let gray50 = Color(hex: 0xF9FAFB)
    public static let gray100 = Color(hex: 0xF3F4F6)
    public static let gray200 = Color(hex: 0xE5E7EB)
    public static let gray300 = Color(hex: 0xD1D5DB)
    public static let gray400 = Color(hex: 0x9CA3AF)
    public static let gray500 = Color(hex: 0x6B7280)
    public static let gray600 = Color(hex: 0x4B5563)
    public static let gray700 = Color(hex: 0x374151)
    public static let gray800 = Color(hex: 0x1F2937)
    public static let gray900 = Color(hex: 0x111827)

    // Indigo (primary)
    public static let indigo50 = Color(hex: 0xEEF2FF)
    public static let indigo100 = Color(hex: 0xE0E7FF)
    public static let indigo200 = Color(hex: 0xC7D2FE)
    public static let indigo600 = Color(hex: 0x4F46E5)
    public static let indigo700 = Color(hex: 0x4338CA)
    public static let indigo900 = Color(hex: 0x312E81)

    // Status palettes
    public static let green100 = Color(hex: 0xDCFCE7), green200 = Color(hex: 0xBBF7D0), green600 = Color(hex: 0x16A34A), green700 = Color(hex: 0x15803D)
    public static let blue100 = Color(hex: 0xDBEAFE), blue200 = Color(hex: 0xBFDBFE), blue600 = Color(hex: 0x2563EB), blue700 = Color(hex: 0x1D4ED8)
    public static let orange100 = Color(hex: 0xFFEDD5), orange200 = Color(hex: 0xFED7AA), orange600 = Color(hex: 0xEA580C), orange700 = Color(hex: 0xC2410C)
    public static let red50 = Color(hex: 0xFEF2F2), red100 = Color(hex: 0xFEE2E2), red200 = Color(hex: 0xFECACA), red600 = Color(hex: 0xDC2626), red700 = Color(hex: 0xB91C1C)
    public static let purple50 = Color(hex: 0xFAF5FF), purple100 = Color(hex: 0xF3E8FF), purple200 = Color(hex: 0xE9D5FF), purple300 = Color(hex: 0xD8B4FE), purple600 = Color(hex: 0x9333EA), purple700 = Color(hex: 0x7E22CE)
    public static let yellow100 = Color(hex: 0xFEF9C3), yellow200 = Color(hex: 0xFEF08A), yellow600 = Color(hex: 0xCA8A04), yellow700 = Color(hex: 0xA16207)
    public static let amber50 = Color(hex: 0xFFFBEB), amber200 = Color(hex: 0xFDE68A), amber700 = Color(hex: 0xB45309)

    /// `rounded-lg` (--radius: 0.5rem)
    public static let radius: CGFloat = 8
}

public extension Color {
    init(hex: UInt32, alpha: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: alpha
        )
    }
}
