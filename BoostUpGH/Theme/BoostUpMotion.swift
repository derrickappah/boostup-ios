import SwiftUI

public enum BoostUpMotion {
    public static let easeOutStrong = Animation.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.18)
    public static let easeInOutStrong = Animation.timingCurve(0.77, 0.0, 0.175, 1.0, duration: 0.22)
    public static let easeDrawer = Animation.timingCurve(0.32, 0.72, 0.0, 1.0, duration: 0.28)
    public static let tactileSpring = Animation.spring(response: 0.28, dampingFraction: 0.78)
}

public struct TactilePressButtonStyle: ButtonStyle {
    public var pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.97) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? pressedScale : 1.0)
            .animation(.timingCurve(0.23, 1.0, 0.32, 1.0, duration: 0.12), value: configuration.isPressed)
    }
}
