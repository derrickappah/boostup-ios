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

            if viewModel.isBootstrapping {
                VStack(spacing: 16) {
                    BoostUpLogo(height: 40)
                    ProgressView().tint(Web.indigo600)
                    Text("Connecting to BoostUp GH...")
                        .font(WebFont.sm)
                        .foregroundStyle(Web.gray500)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if !viewModel.isSignedIn {
                AuthScreen(viewModel: viewModel)
            } else {
                VStack(spacing: 0) {
                    // Top Web Navbar
                    VStack(spacing: 0) {
                        HStack {
                            Button {
                                withAnimation(BoostUpMotion.easeOutStrong) {
                                    currentPage = .home
                                    menuOpen = false
                                }
                            } label: {
                                BoostUpLogo(height: 32)
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button {
                                withAnimation(BoostUpMotion.easeOutStrong) {
                                    menuOpen.toggle()
                                }
                            } label: {
                                Image(systemName: menuOpen ? "xmark" : "line.3.horizontal")
                                    .font(.system(size: 20, weight: .medium))
                                    .foregroundStyle(Web.gray700)
                                    .frame(width: 40, height: 40)
                                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(menuOpen ? Web.gray100 : .clear))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Toggle menu")
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Web.white)
                        .overlay(alignment: .bottom) {
                            Rectangle().fill(Web.gray200).frame(height: 1)
                        }

                        if menuOpen {
                            mobileMenu
                                .transition(.opacity.combined(with: .move(edge: .top)))
                        }
                    }
                    .shadow(color: .black.opacity(0.05), radius: 4, y: 2)
                    .zIndex(10)

                    // Active Page
                    Group {
                        switch currentPage {
                        case .home:
                            HomeDashboardScreen(
                                viewModel: viewModel,
                                onOpenOrders: { currentPage = .orders },
                                onOpenTransactions: { currentPage = .transactions }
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
                }
            }

            if let toast = viewModel.toastMessage {
                ToastOverlay(message: toast) {
                    withAnimation { viewModel.dismissToast() }
                }
                .padding(.bottom, 20)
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
            await viewModel.bootstrap()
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
        .frame(maxHeight: 420)
        .background(Web.white)
        .overlay(alignment: .bottom) {
            Rectangle().fill(Web.gray200).frame(height: 1)
        }
    }
}
