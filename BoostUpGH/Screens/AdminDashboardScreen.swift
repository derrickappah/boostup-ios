import SwiftUI
import BoostUpCore

public struct AdminDashboardScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onBackToHome: () -> Void

    @State private var section: Int = 0
    @State private var userQuery: String = ""

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Button(action: onBackToHome) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Web.gray700)
                    }
                    Text("Admin Dashboard")
                        .font(WebFont.xlBold)
                        .foregroundStyle(Web.gray900)
                    Spacer()
                    if viewModel.isLoadingAdmin {
                        ProgressView().tint(Web.indigo600)
                    }
                }

                WebSegmentToggle(options: ["Stats", "Deposits", "Orders", "Users"], selection: $section)

                if section == 0 {
                    statsSection
                } else if section == 1 {
                    depositsSection
                } else if section == 2 {
                    ordersSection
                } else {
                    usersSection
                }
            }
            .padding(16)
        }
        .background(Web.gray50)
        .refreshable {
            await viewModel.loadAdminData(daysBack: viewModel.adminDaysFilter)
        }
    }

    private var statsSection: some View {
        let s = viewModel.adminStats
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
            kpiCard("Revenue", cedi(s.totalRevenue))
            kpiCard("Deposits", cedi(s.totalDeposits))
            kpiCard("Total Orders", "\(s.totalOrders)")
            kpiCard("Pending Orders", "\(s.pendingOrders)")
            kpiCard("Total Users", "\(s.totalUsers)")
            kpiCard("Open Tickets", "\(s.openTickets)")
        }
    }

    private func kpiCard(_ title: String, _ value: String) -> some View {
        WebCard(padding: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(WebFont.xsMedium).foregroundStyle(Web.gray500)
                Text(value).font(WebFont.xlBold.monospacedDigit()).foregroundStyle(Web.gray900)
            }
        }
    }

    private var depositsSection: some View {
        WebCard(padding: 16) {
            if viewModel.adminPendingDeposits.isEmpty {
                WebEmptyState(icon: "checkmark.circle", title: "No pending deposits")
            } else {
                VStack(spacing: 10) {
                    ForEach(viewModel.adminPendingDeposits) { tx in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(cedi(tx.amount)).font(WebFont.smSemibold.monospacedDigit()).foregroundStyle(Web.gray900)
                                Spacer()
                                WebIdChip(tx.referenceCode)
                            }
                            HStack(spacing: 12) {
                                Button("Approve") { Task { await viewModel.adminApproveDeposit(tx) } }
                                    .font(WebFont.xsMedium).foregroundStyle(Web.green600)
                                Button("Reject") { Task { await viewModel.adminRejectDeposit(transactionId: tx.id) } }
                                    .font(WebFont.xsMedium).foregroundStyle(Web.red600)
                            }
                        }
                        .padding(12)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                    }
                }
            }
        }
    }

    private var ordersSection: some View {
        WebCard(padding: 16) {
            VStack(spacing: 10) {
                ForEach(viewModel.adminOrders) { order in
                    VStack(alignment: .leading, spacing: 6) {
                        WebOrderRow(order: order)
                        Button("Retry Order") {
                            Task { await viewModel.adminRetryOrder(orderId: order.id) }
                        }
                        .font(WebFont.xsMedium)
                        .foregroundStyle(Web.indigo600)
                        .padding(.horizontal, 4)
                    }
                }
            }
        }
    }

    private var usersSection: some View {
        VStack(spacing: 12) {
            HStack(spacing: 8) {
                WebTextField("Search name, email, phone...", text: $userQuery, leadingIcon: "magnifyingglass")
                Button("Search") {
                    Task { await viewModel.adminSearchUsers(query: userQuery) }
                }
                .font(WebFont.smMedium)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .frame(height: 44)
                .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo600))
            }

            WebCard(padding: 16) {
                VStack(spacing: 8) {
                    ForEach(viewModel.adminUsers) { user in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(user.displayName).font(WebFont.smMedium).foregroundStyle(Web.gray900)
                                Text(user.phoneNumber ?? user.email ?? user.id).font(WebFont.xs).foregroundStyle(Web.gray500)
                            }
                            Spacer()
                            Text(cedi(user.balance)).font(WebFont.smSemibold.monospacedDigit()).foregroundStyle(Web.indigo600)
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                        .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                    }
                }
            }
        }
    }
}
