import SwiftUI
import BoostUpCore

public enum BoostUpPage: String, CaseIterable, Identifiable {
    case home, services, orders, transactions, support, admin

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .home: return "Home"
        case .services: return "Services"
        case .orders: return "Orders"
        case .transactions: return "Transactions"
        case .support: return "Support"
        case .admin: return "Admin"
        }
    }

    public var icon: String {
        switch self {
        case .home: return "house"
        case .services: return "shippingbox"
        case .orders: return "clock.arrow.circlepath"
        case .transactions: return "doc.text"
        case .support: return "questionmark.circle"
        case .admin: return "shield"
        }
    }
}

@main
public struct BoostUpGHApp: App {
    @State private var viewModel = BoostUpViewModel()

    public init() {}

    public var body: some Scene {
        WindowGroup {
            BoostUpAppRoot(viewModel: viewModel)
        }
    }
}

public struct BoostUpAppRoot: View {
    @Bindable var viewModel: BoostUpViewModel
    @Environment(\.scenePhase) private var scenePhase

    @State private var currentPage: BoostUpPage = .home
    @State private var menuOpen: Bool = false
    @State private var externalWebLink: WebLink?
    @State private var splashMinimumElapsed: Bool = false

    private struct WebMenuLink: Identifiable {
        let id: String
        let label: String
        let icon: String
        let path: String
    }

    private let webOnlyLinks: [WebMenuLink] = [
        WebMenuLink(id: "api", label: "API", icon: "chevron.left.forwardslash.chevron.right", path: "/api-docs"),
        WebMenuLink(id: "reward", label: "Claim Reward", icon: "gift", path: "/reward"),
        WebMenuLink(id: "faq", label: "FAQ and Update", icon: "bubble.left.and.exclamationmark.bubble.right", path: "/faq"),
        WebMenuLink(id: "terms", label: "Terms", icon: "doc.plaintext", path: "/terms")
    ]

    public var body: some View {
        ZStack(alignment: .bottom) {
            Web.gray50.ignoresSafeArea()

            if viewModel.isBootstrapping || !splashMinimumElapsed {
                BoostUpSplashView()
                    .transition(.opacity)
            } else if !viewModel.isSignedIn {
                AuthScreen(viewModel: viewModel)
            } else {
                ZStack(alignment: .bottom) {
                    // Active Page
                    Group {
                        switch currentPage {
                        case .home:
                            HomeDashboardScreen(
                                viewModel: viewModel,
                                onOpenOrders: { currentPage = .orders },
                                onOpenTransactions: { currentPage = .transactions },
                                onOpenServices: { currentPage = .services },
                                onOpenAdmin: {
                                    currentPage = .admin
                                    Task { await viewModel.loadAdminData(daysBack: viewModel.adminDaysFilter) }
                                }
                            )
                        case .services:
                            OrderHubScreen(
                                viewModel: viewModel,
                                onNavigateToWallet: { currentPage = .transactions }
                            )
                        case .orders:
                            OrdersHistoryScreen(
                                viewModel: viewModel,
                                onNavigateToOrder: { currentPage = .services }
                            )
                        case .transactions:
                            WalletScreen(viewModel: viewModel)
                        case .support:
                            SupportScreen(viewModel: viewModel)
                        case .admin:
                            AdminDashboardScreen(
                                viewModel: viewModel,
                                onBackToHome: { currentPage = .home }
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .safeAreaInset(edge: .top, spacing: 0) {
                        if currentPage == .admin {
                            HStack {
                                Button {
                                    withAnimation(BoostUpMotion.easeOutStrong) {
                                        currentPage = .home
                                    }
                                } label: {
                                    BoostUpLogo(height: 30)
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                if viewModel.isAdmin {
                                    Button {
                                        withAnimation(BoostUpMotion.easeOutStrong) {
                                            currentPage = .admin
                                        }
                                        Task { await viewModel.loadAdminData(daysBack: viewModel.adminDaysFilter) }
                                    } label: {
                                        Image(systemName: "shield.lefthalf.filled")
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(currentPage == .admin ? .white : Web.indigo600)
                                            .frame(width: 36, height: 36)
                                            .background(Circle().fill(currentPage == .admin ? Web.indigo600 : Web.indigo50))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Web.white.opacity(0.92))
                            .overlay(alignment: .bottom) {
                                Rectangle().fill(Web.gray200).frame(height: 1)
                            }
                        }
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) {
                        Color.clear.frame(height: 82)
                    }

                    // Floating Liquid Glass Bottom Navigation
                    LiquidGlassBottomNav(currentPage: $currentPage)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 8)
                        .zIndex(100)
                }
            }

            if let toast = viewModel.toastMessage {
                ToastOverlay(message: toast) {
                    withAnimation { viewModel.dismissToast() }
                }
                .padding(.bottom, viewModel.isSignedIn ? 92 : 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: toast) {
                    try? await Task.sleep(nanoseconds: 3_500_000_000)
                    if viewModel.toastMessage == toast {
                        withAnimation { viewModel.dismissToast() }
                    }
                }
            }
        }
        .preferredColorScheme(.light)
        .task {
            async let minDelay: Void = {
                try? await Task.sleep(nanoseconds: 1_500_000_000)
            }()
            await viewModel.bootstrap()
            await minDelay
            withAnimation(.easeOut(duration: 0.3)) {
                splashMinimumElapsed = true
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await viewModel.onAppResumed() }
            }
        }
        .sheet(item: $viewModel.activeCheckout, onDismiss: {
            Task { await viewModel.onAppResumed() }
        }) { launch in
            if let url = URL(string: launch.checkoutUrl) {
                SafariCheckoutView(url: url).ignoresSafeArea()
            }
        }
        .sheet(item: $externalWebLink) { item in
            SafariCheckoutView(url: item.url).ignoresSafeArea()
        }
    }

    private var mobileMenu: some View {
        ScrollView {
            VStack(spacing: 8) {
                let nativePages: [BoostUpPage] = viewModel.isAdmin
                    ? [.home, .services, .orders, .transactions, .support, .admin]
                    : [.home, .services, .orders, .transactions, .support]

                ForEach(nativePages) { page in
                    let active = currentPage == page
                    Button {
                        withAnimation(BoostUpMotion.easeOutStrong) {
                            currentPage = page
                            menuOpen = false
                        }
                        if page == .admin {
                            Task { await viewModel.loadAdminData(daysBack: viewModel.adminDaysFilter) }
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: page.icon).font(.system(size: 16))
                            Text(page.label).font(WebFont.smMedium)
                            Spacer()
                        }
                        .foregroundStyle(active ? .white : Web.gray700)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(active ? Web.indigo600 : Web.gray50))
                        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(active ? Web.indigo600 : Web.gray200, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                ForEach(webOnlyLinks) { link in
                    Button {
                        menuOpen = false
                        if let url = URL(string: "\(viewModel.session.baseUrl)\(link.path)") {
                            externalWebLink = WebLink(url: url)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: link.icon).font(.system(size: 16))
                            Text(link.label).font(WebFont.smMedium)
                            Spacer()
                            Image(systemName: "arrow.up.right").font(.system(size: 11)).foregroundStyle(Web.gray400)
                        }
                        .foregroundStyle(Web.gray700)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                }

                Divider().padding(.vertical, 6)

                Button {
                    menuOpen = false
                    Task { await viewModel.signOut() }
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "rectangle.portrait.and.arrow.right").font(.system(size: 16))
                        Text("Logout").font(WebFont.smMedium)
                        Spacer()
                    }
                    .foregroundStyle(Web.red600)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.red50))
                }
                .buttonStyle(.plain)
            }
            .padding(16)
        }
        .background(Web.white)
    }
}

// MARK: - Liquid Glass Bottom Navigation

private struct LiquidGlassBottomNav: View {
    @Binding var currentPage: BoostUpPage

    private let dockPages: [BoostUpPage] = [.home, .services, .orders, .transactions, .support]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(dockPages) { page in
                let isSelected = currentPage == page
                Button {
                    guard currentPage != page else { return }
                    withAnimation(.easeOut(duration: 0.16)) {
                        currentPage = page
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: page.icon)
                            .font(.system(size: 17, weight: isSelected ? .semibold : .regular))
                        Text(shortLabel(for: page))
                            .font(.system(size: 10, weight: isSelected ? .semibold : .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? Web.indigo600 : Web.gray600)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(
                        Capsule()
                            .fill(isSelected ? Web.indigo600.opacity(0.14) : .clear)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .liquidGlassCapsule()
    }

    private func shortLabel(for page: BoostUpPage) -> String {
        switch page {
        case .transactions: return "Wallet"
        default: return page.label
        }
    }
}

private extension View {
    @ViewBuilder
    func liquidGlassCapsule() -> some View {
        if #available(iOS 26.0, *) {
            self.glassEffect(.regular, in: Capsule())
        } else {
            self
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.65), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
        }
    }
}

// MARK: - Splash Screen

private struct BoostUpSplashView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let scaleX = min(geo.size.width / 390.0, 1.25)
            let barWidth = 100.0 * scaleX
            let barSpacing = 13.0 * scaleX

            ZStack {
                Color.white.ignoresSafeArea()

                // Center brand lockup
                VStack(spacing: 20) {
                    HStack(spacing: 10) {
                        SplashLogoMark()
                            .frame(width: 64, height: 68)
                            .accessibilityLabel("BoostUpGH logo")

                        HStack(spacing: 0) {
                            Text("BoostUpG")
                            Text("H")
                                .overlay(alignment: .topTrailing) {
                                    SplashSantaHat()
                                        .frame(width: 34, height: 30)
                                        .offset(x: 16, y: -10)
                                        .accessibilityHidden(true)
                                }
                        }
                        .font(.system(size: 40, weight: .heavy))
                        .tracking(-1.5)
                        .foregroundStyle(Color(hex: 0x1A1C2E))
                    }

                    Text("Grow your social media")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Color(hex: 0x5A5D75))
                }
                .position(x: geo.size.width / 2, y: max(geo.size.height * 0.37, 220))

                // Bottom animated growth bars
                VStack {
                    Spacer()
                    HStack(alignment: .bottom, spacing: barSpacing) {
                        SplashAnimatedBar(
                            color: Color(hex: 0xE5483B),
                            width: barWidth,
                            height: 120,
                            riseDelay: 0.00,
                            breatheDelay: 1.30,
                            reduceMotion: reduceMotion
                        )
                        SplashAnimatedBar(
                            color: Color(hex: 0xF9BD2B),
                            width: barWidth,
                            height: 200,
                            riseDelay: 0.18,
                            breatheDelay: 1.55,
                            reduceMotion: reduceMotion
                        )
                        SplashAnimatedBar(
                            color: Color(hex: 0x22A35A),
                            width: barWidth,
                            height: 300,
                            riseDelay: 0.36,
                            breatheDelay: 1.80,
                            reduceMotion: reduceMotion
                        )
                    }
                    .accessibilityHidden(true)
                }
                .ignoresSafeArea(edges: .bottom)
            }
        }
    }
}

private struct SplashAnimatedBar: View {
    let color: Color
    let width: CGFloat
    let height: CGFloat
    let riseDelay: Double
    let breatheDelay: Double
    let reduceMotion: Bool

    @State private var scaleY: CGFloat = 0

    var body: some View {
        UnevenRoundedRectangle(
            topLeadingRadius: 24,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: 24
        )
        .fill(color)
        .frame(width: width, height: height)
        .scaleEffect(x: 1, y: reduceMotion ? 1 : scaleY, anchor: .bottom)
        .task {
            guard !reduceMotion else {
                scaleY = 1
                return
            }
            if riseDelay > 0 {
                try? await Task.sleep(nanoseconds: UInt64(riseDelay * 1_000_000_000))
            }
            withAnimation(.timingCurve(0.34, 1.35, 0.64, 1.0, duration: 0.8)) {
                scaleY = 1.0
            }
            let waitUntilBreathe = max(0, breatheDelay - riseDelay)
            if waitUntilBreathe > 0 {
                try? await Task.sleep(nanoseconds: UInt64(waitUntilBreathe * 1_000_000_000))
            }
            withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                scaleY = 0.92
            }
        }
    }
}

private struct SplashLogoMark: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 72.0
            let sy = size.height / 76.0

            func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) -> Path {
                Path(roundedRect: CGRect(x: x * sx, y: y * sy, width: w * sx, height: h * sy), cornerRadius: r * sx)
            }

            context.fill(rect(17, 47, 9, 9, 1.5), with: .color(Color(hex: 0xE5483B)))
            context.fill(rect(31, 41, 9, 15, 1.5), with: .color(Color(hex: 0xF9BD2B)))
            context.fill(rect(45, 35, 9, 21, 1.5), with: .color(Color(hex: 0x22A35A)))

            let strokeStyle = StrokeStyle(
                lineWidth: 5 * sx,
                lineCap: .round,
                lineJoin: .round
            )
            let ink = GraphicsContext.Shading.color(Color(hex: 0x1A1C2E))

            var bubble = Path()
            bubble.move(to: CGPoint(x: 38 * sx, y: 14 * sy))
            bubble.addLine(to: CGPoint(x: 14 * sx, y: 14 * sy))
            bubble.addQuadCurve(to: CGPoint(x: 8 * sx, y: 20 * sy), control: CGPoint(x: 8 * sx, y: 14 * sy))
            bubble.addLine(to: CGPoint(x: 8 * sx, y: 56 * sy))
            bubble.addQuadCurve(to: CGPoint(x: 14 * sx, y: 62 * sy), control: CGPoint(x: 8 * sx, y: 62 * sy))
            bubble.addLine(to: CGPoint(x: 20 * sx, y: 62 * sy))
            bubble.addLine(to: CGPoint(x: 20 * sx, y: 71 * sy))
            bubble.addLine(to: CGPoint(x: 31 * sx, y: 62 * sy))
            bubble.addLine(to: CGPoint(x: 56 * sx, y: 62 * sy))
            bubble.addQuadCurve(to: CGPoint(x: 62 * sx, y: 56 * sy), control: CGPoint(x: 62 * sx, y: 62 * sy))
            bubble.addLine(to: CGPoint(x: 62 * sx, y: 36 * sy))
            context.stroke(bubble, with: ink, style: strokeStyle)

            var trend = Path()
            trend.move(to: CGPoint(x: 17 * sx, y: 42 * sy))
            trend.addLine(to: CGPoint(x: 30 * sx, y: 29 * sy))
            trend.addLine(to: CGPoint(x: 38 * sx, y: 36 * sy))
            trend.addLine(to: CGPoint(x: 62 * sx, y: 12 * sy))
            context.stroke(trend, with: ink, style: strokeStyle)

            var arrowHead = Path()
            arrowHead.move(to: CGPoint(x: 50 * sx, y: 11 * sy))
            arrowHead.addLine(to: CGPoint(x: 63 * sx, y: 11 * sy))
            arrowHead.addLine(to: CGPoint(x: 63 * sx, y: 24 * sy))
            context.stroke(arrowHead, with: ink, style: strokeStyle)
        }
    }
}

private struct SplashSantaHat: View {
    var body: some View {
        Canvas { context, size in
            let sx = size.width / 34.0
            let sy = size.height / 30.0

            var hat = Path()
            hat.move(to: CGPoint(x: 3 * sx, y: 20 * sy))
            hat.addCurve(
                to: CGPoint(x: 22 * sx, y: 4 * sy),
                control1: CGPoint(x: 5 * sx, y: 8 * sy),
                control2: CGPoint(x: 14 * sx, y: 1 * sy)
            )
            hat.addCurve(
                to: CGPoint(x: 30 * sx, y: 19 * sy),
                control1: CGPoint(x: 27 * sx, y: 6 * sy),
                control2: CGPoint(x: 30 * sx, y: 12 * sy)
            )
            hat.addLine(to: CGPoint(x: 24 * sx, y: 13 * sy))
            hat.addLine(to: CGPoint(x: 22 * sx, y: 22 * sy))
            hat.closeSubpath()
            context.fill(hat, with: .color(Color(hex: 0xE5533F)))

            context.drawLayer { layer in
                layer.translateBy(x: 12 * sx, y: 21 * sy)
                layer.rotate(by: .degrees(4))
                layer.translateBy(x: -12 * sx, y: -21 * sy)
                let brim = Path(
                    roundedRect: CGRect(x: 0, y: 18 * sy, width: 25 * sx, height: 7 * sy),
                    cornerRadius: 3.5 * sx
                )
                layer.fill(brim, with: .color(.white))
                layer.stroke(brim, with: .color(Color(hex: 0xD9DAE3)), lineWidth: 1 * sx)
            }

            let pom = Path(ellipseIn: CGRect(x: (29 - 4.5) * sx, y: (21 - 4.5) * sy, width: 9 * sx, height: 9 * sy))
            context.fill(pom, with: .color(.white))
            context.stroke(pom, with: .color(Color(hex: 0xD9DAE3)), lineWidth: 1 * sx)
        }
    }
}
