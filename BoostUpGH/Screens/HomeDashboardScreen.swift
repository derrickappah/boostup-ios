import SwiftUI
import BoostUpCore

public struct HomeDashboardScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onOpenOrders: () -> Void
    let onOpenTransactions: () -> Void

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                // Welcome back, Name! (mirrors Dashboard.jsx)
                HStack(spacing: 4) {
                    Text("Welcome back,")
                        .font(WebFont.smMedium)
                        .foregroundStyle(Web.gray600)
                    Text("\(viewModel.profile?.displayName ?? "Member")!")
                        .font(WebFont.smSemibold)
                        .foregroundStyle(Web.gray900)
                }

                // 2-Column DashboardStats (mirrors DashboardStats.jsx)
                HStack(spacing: 14) {
                    WebCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: Web.radius).fill(Web.green100)
                                    Image(systemName: "wallet.pass")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(Web.green600)
                                }
                                .frame(width: 40, height: 40)

                                Text(cedi(viewModel.profile?.balance ?? 0.0))
                                    .font(WebFont.xlBold.monospacedDigit())
                                    .foregroundStyle(Web.gray900)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                            }
                            Text("Current Balance")
                                .font(WebFont.xsMedium)
                                .foregroundStyle(Web.gray600)
                        }
                    }

                    WebCard(padding: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(spacing: 10) {
                                ZStack {
                                    RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo100)
                                    Image(systemName: "cart")
                                        .font(.system(size: 18, weight: .semibold))
                                        .foregroundStyle(Web.indigo600)
                                }
                                .frame(width: 40, height: 40)

                                Text("\(viewModel.orders.count)")
                                    .font(WebFont.xlBold.monospacedDigit())
                                    .foregroundStyle(Web.gray900)
                            }
                            Text("Total Orders")
                                .font(WebFont.xsMedium)
                                .foregroundStyle(Web.gray600)
                        }
                    }
                }

                // Deposit Here Card (mirrors DashboardDeposit.jsx)
                DepositHereCard(viewModel: viewModel, onViewTransactions: onOpenTransactions)

                // Place New Order Card (mirrors DashboardOrderForm.jsx)
                PlaceNewOrderCard(viewModel: viewModel)

                // Recent Orders Card (mirrors DashboardOrders.jsx)
                WebCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 14) {
                        WebSectionHeader("Recent Orders", actionTitle: "See More", action: onOpenOrders)

                        if viewModel.orders.isEmpty {
                            WebEmptyState(
                                icon: "tray",
                                title: "No orders yet",
                                subtitle: "Place your first order above to see it tracked here."
                            )
                        } else {
                            VStack(spacing: 8) {
                                ForEach(viewModel.orders.prefix(5)) { order in
                                    WebOrderRow(order: order)
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .background(Web.gray50)
        .refreshable {
            await viewModel.refreshProfileAndWallet()
            await viewModel.refreshOrders(syncWithProviders: true)
            await viewModel.refreshCatalog()
        }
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
