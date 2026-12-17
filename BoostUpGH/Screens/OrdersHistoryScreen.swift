import SwiftUI
import BoostUpCore

public struct OrdersHistoryScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onNavigateToOrder: () -> Void

    @State private var selectedStatus: String = "All"
    @State private var searchText: String = ""

    private let statuses = ["All", "Pending", "Processing", "Completed", "Partial", "Cancelled"]

    private var filteredOrders: [OrderRecord] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return viewModel.orders.filter { order in
            let matchesStatus = selectedStatus == "All" || order.status.localizedCaseInsensitiveContains(selectedStatus)
            let matchesSearch = q.isEmpty
                || order.displayTitle.localizedCaseInsensitiveContains(q)
                || order.link.localizedCaseInsensitiveContains(q)
                || order.id.localizedCaseInsensitiveContains(q)
                || order.displayPlatform.localizedCaseInsensitiveContains(q)
            return matchesStatus && matchesSearch
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Status Filter Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(statuses, id: \.self) { status in
                                let active = selectedStatus == status
                                Button {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                        selectedStatus = status
                                    }
                                } label: {
                                    Text(status)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(active ? .white : .primary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule().fill(active ? Web.indigo600 : Color(.secondarySystemGroupedBackground))
                                        )
                                }
                                .buttonStyle(TactilePressButtonStyle())
                            }
                        }
                        .padding(.horizontal, 16)
                    }

                    // Order count
                    Text("\(filteredOrders.count) \(filteredOrders.count == 1 ? "order" : "orders")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)

                    if viewModel.isLoadingOrders && viewModel.orders.isEmpty {
                        ProgressView("Loading orders...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 48)
                    } else if filteredOrders.isEmpty {
                        VStack(spacing: 12) {
                            Image(systemName: "bag")
                                .font(.system(size: 30))
                                .foregroundStyle(.secondary)
                            Text("No Orders Found")
                                .font(.system(size: 16, weight: .semibold))
                            Text(selectedStatus == "All" && searchText.isEmpty
                                 ? "Place your first boost to track delivery here."
                                 : "Try another status filter or search query.")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                            if selectedStatus == "All" && searchText.isEmpty {
                                Button("Browse Services", action: onNavigateToOrder)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                    .background(Capsule().fill(Web.indigo600))
                                    .padding(.top, 4)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 40)
                        .padding(.horizontal, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                        .padding(.horizontal, 16)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(filteredOrders.enumerated()), id: \.element.id) { idx, order in
                                AppleOrderDetailRow(
                                    order: order,
                                    onCancel: {
                                        Task { await viewModel.cancelOrder(orderId: order.id) }
                                    },
                                    onRefill: {
                                        Task { await viewModel.requestOrderRefill(order: order) }
                                    }
                                )
                                if idx < filteredOrders.count - 1 {
                                    Divider().padding(.leading, 66)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                        .padding(.horizontal, 16)
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 110)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Orders")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Search orders, links, or IDs")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await viewModel.refreshOrders(syncWithProviders: true) }
                    } label: {
                        if viewModel.isSyncingOrders {
                            ProgressView()
                        } else {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .foregroundStyle(Web.indigo600)
                        }
                    }
                    .disabled(viewModel.isSyncingOrders)
                }
            }
            .refreshable {
                await viewModel.refreshOrders(syncWithProviders: true)
            }
        }
    }
}

private struct AppleOrderDetailRow: View {
    let order: OrderRecord
    let onCancel: () -> Void
    let onRefill: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 12) {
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
                        .lineLimit(2)

                    HStack(spacing: 6) {
                        Text("Qty \(order.quantity)")
                        if let remains = order.remains {
                            Text("• \(remains) left")
                        }
                        Text("• #\(order.id.prefix(6))")
                    }
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)

                    if !order.link.isEmpty {
                        Text(order.link)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundStyle(.tertiary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                VStack(alignment: .trailing, spacing: 5) {
                    Text(cedi(order.totalCost))
                        .font(.system(size: 15, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                    WebStatusChip(order.status)
                }
            }

            if order.canCancel || order.canRefill {
                HStack(spacing: 10) {
                    if order.canCancel {
                        Button(action: onCancel) {
                            Label("Cancel", systemImage: "xmark.circle")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Web.red600)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Web.red50))
                        }
                        .buttonStyle(.plain)
                    }
                    if order.canRefill {
                        Button(action: onRefill) {
                            Label("Refill", systemImage: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Web.indigo600)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Capsule().fill(Web.indigo50))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.leading, 52)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
