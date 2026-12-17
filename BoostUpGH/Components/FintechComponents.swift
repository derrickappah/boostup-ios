import SwiftUI
import SafariServices
import BoostUpCore

// MARK: - Card

/// `bg-white border-2 border-gray-300 rounded-lg p-6 shadow-xl`
public struct WebCard<Content: View>: View {
    var padding: CGFloat = 20
    let content: Content

    public init(padding: CGFloat = 20, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    public var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: Web.radius, style: .continuous)
                    .fill(Web.white)
                    .shadow(color: .black.opacity(0.10), radius: 14, x: 0, y: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Web.radius, style: .continuous)
                    .stroke(Web.gray300, lineWidth: 2)
            )
    }
}

// MARK: - Form controls

/// `text-sm font-medium text-gray-700 mb-2`
public struct WebLabel: View {
    let text: String
    public init(_ text: String) { self.text = text }
    public var body: some View {
        Text(text).font(WebFont.smMedium).foregroundStyle(Web.gray700)
    }
}

/// `h-11 rounded-lg border-gray-300` with indigo focus ring.
public struct WebTextField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var leadingIcon: String?
    var isSecure: Bool = false
    var hasError: Bool = false

    @FocusState private var focused: Bool
    @State private var reveal = false

    public init(_ placeholder: String, text: Binding<String>, keyboard: UIKeyboardType = .default, leadingIcon: String? = nil, isSecure: Bool = false, hasError: Bool = false) {
        self.placeholder = placeholder
        self._text = text
        self.keyboard = keyboard
        self.leadingIcon = leadingIcon
        self.isSecure = isSecure
        self.hasError = hasError
    }

    public var body: some View {
        HStack(spacing: 8) {
            if let leadingIcon {
                Image(systemName: leadingIcon)
                    .font(.system(size: 14))
                    .foregroundStyle(Web.gray400)
            }
            Group {
                if isSecure && !reveal {
                    SecureField(placeholder, text: $text)
                } else {
                    TextField(placeholder, text: $text)
                        .keyboardType(keyboard)
                }
            }
            .font(WebFont.sm)
            .foregroundStyle(Web.gray900)
            .textInputAutocapitalization(keyboard == .default ? .sentences : .never)
            .autocorrectionDisabled(keyboard != .default || isSecure)
            .focused($focused)

            if isSecure {
                Button { reveal.toggle() } label: {
                    Image(systemName: reveal ? "eye.slash" : "eye")
                        .font(.system(size: 16))
                        .foregroundStyle(Web.gray400)
                }
            }
        }
        .padding(.horizontal, 12)
        .frame(height: 44)
        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.white))
        .overlay(
            RoundedRectangle(cornerRadius: Web.radius)
                .stroke(hasError ? Web.red600 : (focused ? Web.indigo600 : Web.gray300), lineWidth: focused ? 2 : 1)
        )
        .animation(BoostUpMotion.easeOutStrong, value: focused)
    }
}

/// Multi-line textarea (`border-2 border-blue-600 min-h-[120px] p-3`).
public struct WebTextArea: View {
    @Binding var text: String
    var placeholder: String
    var minHeight: CGFloat = 120

    public init(text: Binding<String>, placeholder: String, minHeight: CGFloat = 120) {
        self._text = text
        self.placeholder = placeholder
        self.minHeight = minHeight
    }

    public var body: some View {
        ZStack(alignment: .topLeading) {
            if text.isEmpty {
                Text(placeholder)
                    .font(WebFont.sm)
                    .foregroundStyle(Web.gray400)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 12)
            }
            TextEditor(text: $text)
                .font(WebFont.sm)
                .scrollContentBackground(.hidden)
                .padding(6)
        }
        .frame(minHeight: minHeight)
        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.white))
        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.blue600, lineWidth: 2))
    }
}

/// `w-full h-11 bg-indigo-600 hover:bg-indigo-700 text-white font-medium rounded-lg`
public struct WebPrimaryButtonStyle: ButtonStyle {
    var color: Color = Web.indigo600
    var pressed: Color = Web.indigo700
    @Environment(\.isEnabled) private var isEnabled

    public init(color: Color = Web.indigo600, pressed: Color = Web.indigo700) {
        self.color = color
        self.pressed = pressed
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(WebFont.smMedium)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(RoundedRectangle(cornerRadius: Web.radius).fill(configuration.isPressed ? pressed : color))
            .opacity(isEnabled ? 1 : 0.5)
            .animation(BoostUpMotion.easeOutStrong, value: configuration.isPressed)
    }
}

/// Outline/secondary button (`bg-white border border-gray-300 text-gray-700`).
public struct WebOutlineButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(WebFont.smMedium)
            .foregroundStyle(Web.gray700)
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(RoundedRectangle(cornerRadius: Web.radius).fill(configuration.isPressed ? Web.gray50 : Web.white))
            .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray300, lineWidth: 1))
    }
}

/// Indigo/gray segmented toggle used on Auth (Login / Sign Up).
public struct WebSegmentToggle: View {
    let options: [String]
    @Binding var selection: Int

    public init(options: [String], selection: Binding<Int>) {
        self.options = options
        self._selection = selection
    }

    public var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(options.enumerated()), id: \.offset) { idx, label in
                let active = selection == idx
                Button {
                    withAnimation(BoostUpMotion.easeOutStrong) { selection = idx }
                } label: {
                    Text(label)
                        .font(WebFont.smMedium)
                        .foregroundStyle(active ? .white : Web.gray700)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(active ? Web.indigo600 : Web.gray100))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

/// Pill filter chip (`bg-indigo-600 text-white` active, `bg-white border-gray-200` otherwise).
public struct WebFilterChip: View {
    let label: String
    let active: Bool
    let action: () -> Void

    public init(_ label: String, active: Bool, action: @escaping () -> Void) {
        self.label = label
        self.active = active
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Text(label)
                .font(WebFont.xsMedium)
                .foregroundStyle(active ? .white : Web.gray700)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: Web.radius).fill(active ? Web.indigo600 : Web.white))
                .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(active ? Web.indigo600 : Web.gray200, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Status chip (mirrors DashboardOrders.getStatusStyles / getStatusIcon)

public struct WebStatusChip: View {
    let status: String

    public init(_ status: String) { self.status = status }

    private var style: (bg: Color, fg: Color, border: Color, icon: String) {
        let s = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if s == "completed" || s == "success" || s == "approved" || s == "resolved" || s == "closed" {
            return (Web.green100, Web.green700, Web.green200, "checkmark.circle")
        } else if s == "processing" || s.contains("in progress") {
            return (Web.blue100, Web.blue700, Web.blue200, "arrow.triangle.2.circlepath")
        } else if s == "partial" {
            return (Web.orange100, Web.orange700, Web.orange200, "arrow.triangle.2.circlepath")
        } else if s.contains("cancel") || s == "failed" || s == "rejected" || s == "submission_failed" {
            return (Web.red100, Web.red700, Web.red200, "xmark.circle")
        } else if s.contains("refund") {
            return (Web.purple100, Web.purple700, Web.purple200, "xmark.circle")
        } else {
            return (Web.yellow100, Web.yellow700, Web.yellow200, "clock")
        }
    }

    public var body: some View {
        let st = style
        HStack(spacing: 4) {
            Image(systemName: st.icon).font(.system(size: 9, weight: .semibold))
            Text(status.replacingOccurrences(of: "_", with: " ").capitalized)
                .font(WebFont.tiny)
        }
        .foregroundStyle(st.fg)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 4).fill(st.bg))
        .overlay(RoundedRectangle(cornerRadius: 4).stroke(st.border, lineWidth: 1))
    }
}

/// `font-mono text-[10px] bg-white border border-gray-200 px-1.5 py-0.5 rounded`
public struct WebIdChip: View {
    let id: String
    public init(_ id: String) { self.id = id }
    public var body: some View {
        Text("ID: \(id)")
            .font(WebFont.mono)
            .foregroundStyle(Web.gray700)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(RoundedRectangle(cornerRadius: 4).fill(Web.white))
            .overlay(RoundedRectangle(cornerRadius: 4).stroke(Web.gray200, lineWidth: 1))
    }
}

// MARK: - Platform icon (mirrors PlatformIcon.jsx lookup)

public enum PlatformIconLookup {
    private static let map: [(String, String)] = [
        ("instagram", "icon_instagram"), ("tiktok", "icon_tiktok"), ("youtube", "icon_youtube"),
        ("facebook", "icon_facebook"), ("twitter", "icon_twitter"), ("whatsapp", "icon_whatsapp"),
        ("telegram", "icon_telegram"), ("spotify", "icon_spotify"), ("snapchat", "icon_snapchat")
    ]

    public static func assetName(_ value: String?) -> String? {
        guard let value, !value.isEmpty else { return nil }
        let str = value.lowercased()
        for (key, asset) in map where str.contains(key) { return asset }
        let words = str.split(whereSeparator: { !$0.isLetter }).map(String.init)
        if words.contains("x") { return "icon_twitter" }
        if str.contains("insta") { return "icon_instagram" }
        if str.contains("yt") { return "icon_youtube" }
        if str.contains("fb") { return "icon_facebook" }
        if str.contains("wa") { return "icon_whatsapp" }
        if str.contains("tg") { return "icon_telegram" }
        if str.contains("snap") { return "icon_snapchat" }
        return nil
    }
}

public struct PlatformIcon: View {
    let platform: String?
    let serviceName: String?
    var size: CGFloat = 20

    public init(platform: String?, serviceName: String? = nil, size: CGFloat = 20) {
        self.platform = platform
        self.serviceName = serviceName
        self.size = size
    }

    public var body: some View {
        if let asset = PlatformIconLookup.assetName(platform) ?? PlatformIconLookup.assetName(serviceName) {
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
        } else {
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.7))
                .foregroundStyle(Web.indigo600)
                .frame(width: size, height: size)
        }
    }
}

// MARK: - Logo

public struct BoostUpLogo: View {
    var height: CGFloat = 32
    public init(height: CGFloat = 32) { self.height = height }
    public var body: some View {
        Image("Logo")
            .resizable()
            .scaledToFit()
            .frame(height: height)
            .accessibilityLabel("BoostUp GH Logo")
    }
}

// MARK: - Section header with "See More"

public struct WebSectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    public init(_ title: String, actionTitle: String? = nil, action: (() -> Void)? = nil) {
        self.title = title
        self.actionTitle = actionTitle
        self.action = action
    }

    public var body: some View {
        HStack {
            Text(title).font(WebFont.xlBold).foregroundStyle(Web.gray900)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(WebFont.smMedium)
                    .foregroundStyle(Web.indigo600)
            }
        }
    }
}

// MARK: - Toast (Sonner-style)

public struct ToastOverlay: View {
    let message: String
    let onDismiss: () -> Void

    public var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle.fill").foregroundStyle(Web.indigo600)
            Text(message)
                .font(WebFont.smMedium)
                .foregroundStyle(Web.gray900)
                .multilineTextAlignment(.leading)
            Spacer(minLength: 4)
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Web.gray400)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.white))
        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
        .shadow(color: .black.opacity(0.12), radius: 12, y: 6)
        .padding(.horizontal, 16)
    }
}

// MARK: - Empty state

public struct WebEmptyState: View {
    let icon: String
    let title: String
    var subtitle: String?

    public init(icon: String, title: String, subtitle: String? = nil) {
        self.icon = icon
        self.title = title
        self.subtitle = subtitle
    }

    public var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.system(size: 30)).foregroundStyle(Web.gray300)
            Text(title).font(WebFont.smMedium).foregroundStyle(Web.gray700)
            if let subtitle {
                Text(subtitle).font(WebFont.xs).foregroundStyle(Web.gray500).multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }
}

// MARK: - Safari

public struct SafariCheckoutView: UIViewControllerRepresentable {
    public let url: URL

    public init(url: URL) { self.url = url }

    public func makeUIViewController(context: Context) -> SFSafariViewController {
        let controller = SFSafariViewController(url: url)
        controller.preferredControlTintColor = UIColor(red: 0.31, green: 0.27, blue: 0.90, alpha: 1)
        return controller
    }

    public func updateUIViewController(_ uiViewController: SFSafariViewController, context: Context) {}
}

public struct WebLink: Identifiable, Equatable {
    public let id = UUID()
    public let url: URL
}

// MARK: - Currency (web shows ₵12.00)

public func cedi(_ amount: Double) -> String {
    String(format: "₵%.2f", amount)
}
