import SwiftUI
import BoostUpCore

public struct OrdersHistoryScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onNavigateToOrder: () -> Void

    @State private var selectedStatus: String = "All"
    @State private var searchText: String = ""

    private let statuses = ["All", "Pending", "Processing", "Completed", "Partial", "Cancelled"]

    private var filteredOrders: [OrderRecord] {
        viewModel.orders.filter { order in
            let matchesStatus = selectedStatus == "All" || order.status.localizedCaseInsensitiveContains(selectedStatus)
            let matchesSearch = searchText.isEmpty
                || order.displayTitle.localizedCaseInsensitiveContains(searchText)
                || order.link.localizedCaseInsensitiveContains(searchText)
                || order.id.localizedCaseInsensitiveContains(searchText)
            return matchesStatus && matchesSearch
        }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Order History")
                        .font(WebFont.xlBold)
                        .foregroundStyle(Web.gray900)
                    Spacer()
                    Button {
                        Task { await viewModel.refreshOrders(syncWithProviders: true) }
                    } label: {
                        Label(viewModel.isSyncingOrders ? "Syncing..." : "Sync Status", systemImage: "arrow.triangle.2.circlepath")
                            .font(WebFont.xsMedium)
                            .foregroundStyle(Web.indigo600)
                    }
                    .disabled(viewModel.isSyncingOrders)
                }

                WebTextField("Search orders, links, or IDs...", text: $searchText, leadingIcon: "magnifyingglass")

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(statuses, id: \.self) { status in
                            WebFilterChip(status, active: selectedStatus == status) {
                                selectedStatus = status
                            }
                        }
                    }
                }

                WebCard(padding: 16) {
                    if filteredOrders.isEmpty {
                        VStack(spacing: 12) {
                            WebEmptyState(icon: "tray", title: "No matching orders")
                            Button("Place New Order", action: onNavigateToOrder)
                                .buttonStyle(WebPrimaryButtonStyle())
                        }
                    } else {
                        VStack(spacing: 10) {
                            ForEach(filteredOrders) { order in
                                VStack(alignment: .leading, spacing: 8) {
                                    WebOrderRow(order: order)

                                    if !order.link.isEmpty {
                                        Text(order.link)
                                            .font(WebFont.mono)
                                            .foregroundStyle(Web.gray500)
                                            .lineLimit(1)
                                            .padding(.horizontal, 4)
                                    }

                                    if order.canCancel || order.canRefill {
                                        HStack(spacing: 12) {
                                            if order.canCancel {
                                                Button("Cancel Order") {
                                                    Task { await viewModel.cancelOrder(orderId: order.id) }
                                                }
                                                .font(WebFont.xsMedium)
                                                .foregroundStyle(Web.red600)
                                            }
                                            if order.canRefill {
                                                Button("Request Refill") {
                                                    Task { await viewModel.requestOrderRefill(order: order) }
                                                }
                                                .font(WebFont.xsMedium)
                                                .foregroundStyle(Web.indigo600)
                                            }
                                        }
                                        .padding(.horizontal, 4)
                                    }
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
            await viewModel.refreshOrders(syncWithProviders: true)
        }
    }
}
