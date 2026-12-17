import SwiftUI

/// Web app uses the system font stack (-apple-system), so SF Pro maps 1:1.
public enum WebFont {
    public static let xs = Font.system(size: 12)
    public static let xsMedium = Font.system(size: 12, weight: .medium)
    public static let tiny = Font.system(size: 10, weight: .medium)
    public static let sm = Font.system(size: 14)
    public static let smMedium = Font.system(size: 14, weight: .medium)
    public static let smSemibold = Font.system(size: 14, weight: .semibold)
    public static let base = Font.system(size: 16)
    public static let lgSemibold = Font.system(size: 18, weight: .semibold)
    public static let xlBold = Font.system(size: 20, weight: .bold)
    public static let x2lBold = Font.system(size: 24, weight: .bold)
    public static let mono = Font.system(size: 10, design: .monospaced)
}
