import SwiftUI
import BoostUpCore

public struct HomeDashboardScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onOpenOrders: () -> Void
    let onOpenTransactions: () -> Void
    var onOpenServices: () -> Void = {}
    var onOpenAdmin: () -> Void = {}

    @State private var showDepositSheet: Bool = false
    @State private var showBoostSheet: Bool = false
    @State private var boostInitialMode: Int = 0
    @State private var boostInitialPromoId: String? = nil

    private let platforms = ["TikTok", "Instagram", "YouTube", "Facebook", "Telegram", "Spotify"]

    private var completedCount: Int {
        viewModel.orders.filter { $0.status.lowercased() == "completed" }.count
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // 1. Apple Wallet-Style Balance Card
                    walletHeroCard

                    // 2. Apple App Store-Style Featured Promos Carousel
                    featuredPromosSection

                    // 3. Horizontal Platform Quick-Boost Carousel
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Quick Boost")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(.primary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 12) {
                                ForEach(platforms, id: \.self) { platform in
                                    Button {
                                        showBoostSheet = true
                                    } label: {
                                        VStack(spacing: 8) {
                                            PlatformIcon(platform: platform, size: 28)
                                                .frame(width: 52, height: 52)
                                                .background(
                                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                        .fill(Color(.secondarySystemGroupedBackground))
                                                )
                                                .overlay(
                                                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                                                        .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
                                                )
                                            Text(platform)
                                                .font(.system(size: 12, weight: .medium))
                                                .foregroundStyle(.primary)
                                        }
                                        .frame(width: 68)
                                    }
                                    .buttonStyle(TactilePressButtonStyle())
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }

                    // 4. Apple Wallet-Style Inset-Grouped Latest Orders
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Latest Orders")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(.primary)
                            Spacer()
                            Button(action: onOpenOrders) {
                                HStack(spacing: 3) {
                                    Text("See All")
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 12, weight: .semibold))
                                }
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(Web.indigo600)
                            }
                            .buttonStyle(.plain)
                        }

                        if viewModel.orders.isEmpty {
                            VStack(spacing: 10) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.secondary)
                                Text("No Orders Yet")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.primary)
                                Text("Tap New Boost above to grow your socials.")
                                    .font(.system(size: 14))
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                            .padding(.horizontal, 16)
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
                            )
                        } else {
                            VStack(spacing: 0) {
                                ForEach(Array(viewModel.orders.prefix(5).enumerated()), id: \.element.id) { index, order in
                                    AppleOrderListRow(order: order)
                                    if index < min(viewModel.orders.count, 5) - 1 {
                                        Divider()
                                            .padding(.leading, 64)
                                    }
                                }
                            }
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
                            )
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 110)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("BoostUp")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 10) {
                        if viewModel.isAdmin {
                            Button(action: onOpenAdmin) {
                                Image(systemName: "shield.lefthalf.filled")
                                    .foregroundStyle(Web.indigo600)
                            }
                        }
                        Button {
                            Task {
                                await viewModel.refreshProfileAndWallet()
                                await viewModel.refreshOrders(syncWithProviders: true)
                            }
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .foregroundStyle(.primary)
                        }
                        Button {
                            Task { await viewModel.signOut() }
                        } label: {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .foregroundStyle(Web.red600)
                        }
                    }
                }
            }
            .refreshable {
                await viewModel.refreshProfileAndWallet()
                await viewModel.refreshOrders(syncWithProviders: true)
                await viewModel.refreshCatalog()
            }
            .sheet(isPresented: $showDepositSheet) {
                AppleAddFundsSheet(
                    viewModel: viewModel,
                    onDismiss: { showDepositSheet = false },
                    onViewTransactions: onOpenTransactions
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
            .sheet(isPresented: $showBoostSheet) {
                AppleNewBoostSheet(
                    viewModel: viewModel,
                    onDismiss: {
                        showBoostSheet = false
                        boostInitialMode = 0
                        boostInitialPromoId = nil
                    },
                    initialMode: boostInitialMode,
                    initialPromoId: boostInitialPromoId
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }

    private var walletHeroCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Available balance")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.secondary)

                Text(cedi(viewModel.profile?.balance ?? 0.0))
                    .font(.system(size: 38, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .contentTransition(.numericText())
            }

            HStack(spacing: 10) {
                Button {
                    showDepositSheet = true
                } label: {
                    Text("Pay Here")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Capsule().fill(Color(hex: 0x161626)))
                }
                .buttonStyle(TactilePressButtonStyle())

                Button {
                    showBoostSheet = true
                } label: {
                    Text("Boost now")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(Capsule().fill(Color(.systemBackground)))
                        .overlay(Capsule().stroke(Color.black.opacity(0.12), lineWidth: 0.75))
                }
                .buttonStyle(TactilePressButtonStyle())
            }

            HStack(spacing: 0) {
                HStack(spacing: 5) {
                    Text("\(viewModel.orders.count)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text("Orders")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 5) {
                    Text("\(completedCount)")
                        .font(.system(size: 14, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    Text("Completed")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
        )
    }

    private var featuredPromosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Promo Offers")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.primary)
                Spacer()
                if !viewModel.promoPackages.isEmpty {
                    Text("\(viewModel.promoPackages.count) active")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            }

            if viewModel.promoPackages.isEmpty {
                Button {
                    boostInitialMode = 1
                    boostInitialPromoId = nil
                    showBoostSheet = true
                } label: {
                    HStack(spacing: 14) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 20, weight: .semibold))
                            .foregroundStyle(Web.indigo600)
                            .frame(width: 44, height: 44)
                            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Web.indigo600.opacity(0.10)))

                        VStack(alignment: .leading, spacing: 3) {
                            Text("SPECIAL OFFERS")
                                .font(.system(size: 10, weight: .bold))
                                .tracking(0.6)
                                .foregroundStyle(.secondary)
                            Text("Bundle Deals & Promos")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(.primary)
                            Text("Curated social growth packs")
                                .font(.system(size: 13))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 4)
                        Text("View")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Web.indigo600)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Web.indigo600.opacity(0.12)))
                    }
                    .padding(16)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                }
                .buttonStyle(TactilePressButtonStyle())
            } else {
                InfinitePromoCarousel(promos: viewModel.promoPackages) { promo in
                    boostInitialMode = 1
                    boostInitialPromoId = promo.id
                    showBoostSheet = true
                }
            }
        }
    }

    private func metricCard(title: String, value: String, icon: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(tint.opacity(0.14)))
                Text(value)
                    .font(.system(size: 19, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
            }
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemGroupedBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
        )
    }
}

private struct InfinitePromoCarousel: View {
    let promos: [PromoPackage]
    let onSelect: (PromoPackage) -> Void

    private let loopMultiplier = 60

    var body: some View {
        let totalItems = promos.count * loopMultiplier
        let startIndex = promos.count * (loopMultiplier / 2)

        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(0..<totalItems, id: \.self) { index in
                        let promo = promos[index % promos.count]
                        Button {
                            onSelect(promo)
                        } label: {
                            VStack(alignment: .leading, spacing: 10) {
                                HStack {
                                    Text("PROMO")
                                        .font(.system(size: 10, weight: .bold))
                                        .tracking(0.6)
                                        .foregroundStyle(Web.indigo600)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Web.indigo600.opacity(0.10)))
                                    Spacer()
                                    PlatformIcon(platform: promo.platform, serviceName: promo.name, size: 20)
                                        .frame(width: 34, height: 34)
                                        .background(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .fill(Color(.tertiarySystemGroupedBackground))
                                        )
                                }

                                VStack(alignment: .leading, spacing: 4) {
                                    Text(promo.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2, reservesSpace: true)
                                        .multilineTextAlignment(.leading)

                                    if let qty = promo.quantity {
                                        Text("Qty \(qty)")
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(.secondary)
                                    }
                                }

                                Spacer(minLength: 2)

                                HStack(alignment: .center) {
                                    Text(cedi(promo.price))
                                        .font(.system(size: 19, weight: .bold, design: .rounded))
                                        .monospacedDigit()
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text("Get")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(Web.indigo600)
                                        .padding(.horizontal, 16)
                                        .padding(.vertical, 7)
                                        .background(Capsule().fill(Web.indigo600.opacity(0.12)))
                                }
                            }
                            .padding(16)
                            .frame(width: 308, height: 174, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .stroke(Color.black.opacity(0.18), lineWidth: 0.75)
                            )
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .id(index)
                    }
                }
                .padding(.vertical, 2)
            }
            .onAppear {
                if !promos.isEmpty {
                    proxy.scrollTo(startIndex, anchor: .leading)
                }
            }
        }
    }
}

private struct AppleOrderListRow: View {
    let order: OrderRecord

    var body: some View {
        HStack(spacing: 12) {
            PlatformIcon(platform: order.displayPlatform, serviceName: order.displayTitle, size: 22)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(order.displayTitle)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text("Qty \(order.quantity) • #\(order.id.prefix(6))")
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text(cedi(order.totalCost))
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                WebStatusChip(order.status)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}

public struct WebOrderRow: View {
    let order: OrderRecord

    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                PlatformIcon(platform: order.displayPlatform, serviceName: order.displayTitle, size: 18)
                Text(order.displayTitle)
                    .font(WebFont.smMedium)
                    .foregroundStyle(Web.gray900)
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(cedi(order.totalCost))
                    .font(WebFont.smSemibold.monospacedDigit())
                    .foregroundStyle(Web.gray900)
            }

            HStack(spacing: 6) {
                Text("(\(order.quantity))")
                    .font(WebFont.xs)
                    .foregroundStyle(Web.gray500)
                WebIdChip(String(order.id.prefix(8)))
                Spacer()
                WebStatusChip(order.status)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
    }
}
