import SwiftUI
import BoostUpCore

/// Apple Cash / Apple Pay-style Add Funds modal sheet.
public struct AppleAddFundsSheet: View {
    @Bindable var viewModel: BoostUpViewModel
    let onDismiss: () -> Void
    var onViewTransactions: (() -> Void)?

    @State private var selectedGatewayId: String?
    @State private var amountText: String = "50"
    private let presets = [10, 25, 50, 100, 250]

    private var activeGateway: PaymentGatewayOption? {
        viewModel.paymentConfig.gateways.first { $0.id == selectedGatewayId }
            ?? viewModel.paymentConfig.gateways.first
    }

    private var numericAmount: Double {
        Double(amountText) ?? 0.0
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    // 1. Apple Cash-style Centered Amount Input
                    VStack(spacing: 14) {
                        HStack(alignment: .firstTextBaseline, spacing: 4) {
                            Text("₵")
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .foregroundStyle(.secondary)
                            TextField("0", text: $amountText)
                                .keyboardType(.decimalPad)
                                .font(.system(size: 52, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: true, vertical: false)
                                .foregroundStyle(.primary)
                        }
                        .padding(.top, 12)

                        // Quick amount pills
                        HStack(spacing: 8) {
                            ForEach(presets, id: \.self) { amt in
                                let isSelected = amountText == "\(amt)"
                                Button {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                        amountText = "\(amt)"
                                    }
                                } label: {
                                    Text("₵\(amt)")
                                        .font(.system(size: 14, weight: .semibold, design: .rounded))
                                        .foregroundStyle(isSelected ? .white : .primary)
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 8)
                                        .background(
                                            Capsule().fill(isSelected ? Web.indigo600 : Color(.secondarySystemGroupedBackground))
                                        )
                                }
                                .buttonStyle(TactilePressButtonStyle())
                            }
                        }
                    }

                    // 2. Inset-Grouped Payment Methods
                    VStack(alignment: .leading, spacing: 8) {
                        Text("PAYMENT METHOD")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 12)

                        VStack(spacing: 0) {
                            ForEach(Array(viewModel.paymentConfig.gateways.enumerated()), id: \.element.id) { index, gw in
                                let selected = activeGateway?.id == gw.id
                                Button {
                                    withAnimation(.easeOut(duration: 0.16)) {
                                        selectedGatewayId = gw.id
                                    }
                                } label: {
                                    HStack(spacing: 12) {
                                        Image(systemName: iconForGateway(gw.id))
                                            .font(.system(size: 16, weight: .semibold))
                                            .foregroundStyle(selected ? .white : Web.indigo600)
                                            .frame(width: 36, height: 36)
                                            .background(
                                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                    .fill(selected ? Web.indigo600 : Web.indigo600.opacity(0.12))
                                            )

                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(gw.label)
                                                .font(.system(size: 15, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Text(gw.subtitle)
                                                .font(.system(size: 12))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }

                                        Spacer(minLength: 8)

                                        if selected {
                                            Image(systemName: "checkmark")
                                                .font(.system(size: 15, weight: .bold))
                                                .foregroundStyle(Web.indigo600)
                                        }
                                    }
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)

                                if index < viewModel.paymentConfig.gateways.count - 1 {
                                    Divider().padding(.leading, 62)
                                }
                            }
                        }
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                    }

                    // 3. Summary Row
                    VStack(spacing: 8) {
                        HStack {
                            Text("Total Charge")
                                .font(.system(size: 15, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(cedi(numericAmount))
                                .font(.system(size: 17, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )

                        Label("Encrypted HTTPS checkout. Balance updates automatically.", systemImage: "lock.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Pay Here")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onDismiss)
                }
                if let onViewTransactions {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("History") {
                            onDismiss()
                            onViewTransactions()
                        }
                        .font(.system(size: 15, weight: .medium))
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard let gw = activeGateway, numericAmount > 0 else { return }
                    Task { await viewModel.startWebCheckout(gateway: gw, amount: numericAmount) }
                } label: {
                    HStack(spacing: 8) {
                        if viewModel.isStartingCheckout {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "lock.fill")
                                .font(.system(size: 14, weight: .semibold))
                            Text("Add \(cedi(numericAmount))")
                                .font(.system(size: 17, weight: .semibold))
                        }
                    }
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Capsule().fill(Web.indigo600))
                }
                .buttonStyle(TactilePressButtonStyle())
                .disabled(viewModel.isStartingCheckout || activeGateway == nil || numericAmount <= 0)
                .opacity((activeGateway == nil || numericAmount <= 0) ? 0.5 : 1.0)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .background(.ultraThinMaterial)
            }
        }
    }

    private func iconForGateway(_ id: String) -> String {
        switch id {
        case "bachs", "expresspay", "moolre_web": return "iphone.radiowaves.left.and.right"
        case "hubtel": return "creditcard.fill"
        case "korapay_ghs", "korapay_ngn": return "globe.africa.fill"
        default: return "banknote.fill"
        }
    }
}

/// Reusable "Deposit Here" card mirroring DashboardDeposit.jsx.
public struct DepositHereCard: View {
    @Bindable var viewModel: BoostUpViewModel
    var onViewTransactions: (() -> Void)?

    @State private var selectedGatewayId: String?
    @State private var amountText: String = "50"
    private let presets = [10, 25, 50, 100, 250]

    private var activeGateway: PaymentGatewayOption? {
        viewModel.paymentConfig.gateways.first { $0.id == selectedGatewayId }
            ?? viewModel.paymentConfig.gateways.first
    }

    public var body: some View {
        WebCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("Deposit Here")
                        .font(WebFont.xlBold)
                        .foregroundStyle(Web.gray900)
                    Spacer()
                    if let onViewTransactions {
                        Button("History", action: onViewTransactions)
                            .font(WebFont.smMedium)
                            .foregroundStyle(Web.indigo600)
                    }
                }

                // Payment Methods
                VStack(alignment: .leading, spacing: 8) {
                    WebLabel("Payment Method")
                    ForEach(viewModel.paymentConfig.gateways) { gw in
                        let selected = activeGateway?.id == gw.id
                        Button {
                            selectedGatewayId = gw.id
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                                    .foregroundStyle(selected ? Web.indigo600 : Web.gray400)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(gw.label)
                                        .font(WebFont.smMedium)
                                        .foregroundStyle(Web.gray900)
                                    Text(gw.subtitle)
                                        .font(WebFont.xs)
                                        .foregroundStyle(Web.gray500)
                                }
                                Spacer()
                            }
                            .padding(12)
                            .background(RoundedRectangle(cornerRadius: Web.radius).fill(selected ? Web.indigo50 : Web.gray50))
                            .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(selected ? Web.indigo600 : Web.gray200, lineWidth: selected ? 1.5 : 1))
                        }
                        .buttonStyle(.plain)
                    }
                }

                // Amount + Presets
                VStack(alignment: .leading, spacing: 8) {
                    WebLabel("Amount (₵)")
                    HStack(spacing: 6) {
                        ForEach(presets, id: \.self) { amt in
                            WebFilterChip("₵\(amt)", active: amountText == "\(amt)") {
                                amountText = "\(amt)"
                            }
                        }
                    }
                    WebTextField("Enter amount", text: $amountText, keyboard: .decimalPad)
                }

                // "You will be charged:" indigo box (mirrors DashboardDeposit.jsx)
                let amt = Double(amountText) ?? 0.0
                HStack {
                    Text("You will be charged:")
                        .font(WebFont.xsMedium)
                        .foregroundStyle(Web.indigo900)
                    Spacer()
                    Text(cedi(amt))
                        .font(WebFont.smSemibold.monospacedDigit())
                        .foregroundStyle(Web.indigo700)
                }
                .padding(12)
                .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo50))
                .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.indigo200, lineWidth: 1))

                Button {
                    guard let gw = activeGateway, let value = Double(amountText) else { return }
                    Task { await viewModel.startWebCheckout(gateway: gw, amount: value) }
                } label: {
                    if viewModel.isStartingCheckout {
                        ProgressView().tint(.white)
                    } else {
                        Text("Deposit Funds")
                    }
                }
                .buttonStyle(WebPrimaryButtonStyle())
                .disabled(viewModel.isStartingCheckout || activeGateway == nil)
            }
        }
    }
}

public struct WalletScreen: View {
    @Bindable var viewModel: BoostUpViewModel

    @State private var searchText: String = ""
    @State private var selectedFilter: String = "All"
    @State private var showAddFundsSheet: Bool = false

    private let filters = ["All", "Deposits", "Orders", "Pending", "Completed"]

    private var filteredTransactions: [TransactionRecord] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return viewModel.transactions.filter { tx in
            let matchesFilter: Bool
            switch selectedFilter {
            case "Deposits": matchesFilter = tx.isCredit
            case "Orders": matchesFilter = !tx.isCredit
            case "Pending": matchesFilter = tx.status.localizedCaseInsensitiveContains("pending")
            case "Completed": matchesFilter = tx.status.localizedCaseInsensitiveContains("complet") || tx.status.localizedCaseInsensitiveContains("success") || tx.status.localizedCaseInsensitiveContains("approv")
            default: matchesFilter = true
            }

            let matchesSearch = q.isEmpty
                || tx.type.localizedCaseInsensitiveContains(q)
                || tx.referenceCode.localizedCaseInsensitiveContains(q)
                || (tx.depositMethod?.localizedCaseInsensitiveContains(q) ?? false)
                || (tx.description?.localizedCaseInsensitiveContains(q) ?? false)

            return matchesFilter && matchesSearch
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Compact Apple Cash-style Balance Card
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("AVAILABLE BALANCE")
                                .font(.system(size: 11, weight: .semibold))
                                .tracking(0.6)
                                .foregroundStyle(.secondary)
                            Text(cedi(viewModel.profile?.balance ?? 0.0))
                                .font(.system(size: 32, weight: .bold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                        }
                        Spacer()
                        Button {
                            showAddFundsSheet = true
                        } label: {
                            Label("Pay Here", systemImage: "plus")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Capsule().fill(Web.indigo600))
                        }
                        .buttonStyle(TactilePressButtonStyle())
                    }
                    .padding(18)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                    .padding(.horizontal, 16)

                    // Filter Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(filters, id: \.self) { filter in
                                let active = selectedFilter == filter
                                Button {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                        selectedFilter = filter
                                    }
                                } label: {
                                    Text(filter)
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

                    // Count
                    Text("\(filteredTransactions.count) \(filteredTransactions.count == 1 ? "transaction" : "transactions")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)

                    if viewModel.isLoadingWallet && viewModel.transactions.isEmpty {
                        ProgressView("Loading transactions...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 48)
                    } else if filteredTransactions.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "creditcard")
                                .font(.system(size: 28))
                                .foregroundStyle(.secondary)
                            Text("No Transactions Found")
                                .font(.system(size: 16, weight: .semibold))
                            Text(selectedFilter == "All" && searchText.isEmpty
                                 ? "Top up your wallet to see your ledger here."
                                 : "Try another filter or search query.")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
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
                            ForEach(Array(filteredTransactions.enumerated()), id: \.element.id) { idx, tx in
                                AppleTransactionRow(tx: tx)
                                if idx < filteredTransactions.count - 1 {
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
            .navigationTitle("Wallet")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Search transactions or references")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await viewModel.verifyPendingDepositsNow() }
                    } label: {
                        Image(systemName: "checkmark.shield")
                            .foregroundStyle(Web.indigo600)
                    }
                    .accessibilityLabel("Verify pending deposits")
                }
            }
            .refreshable {
                await viewModel.refreshProfileAndWallet()
            }
            .sheet(isPresented: $showAddFundsSheet) {
                AppleAddFundsSheet(
                    viewModel: viewModel,
                    onDismiss: { showAddFundsSheet = false }
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}

private struct AppleTransactionRow: View {
    let tx: TransactionRecord

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: tx.isCredit ? "arrow.down.left" : "arrow.up.right")
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(tx.isCredit ? Web.green600 : Web.indigo600)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill((tx.isCredit ? Web.green600 : Web.indigo600).opacity(0.12))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(tx.depositMethod?.capitalized ?? tx.type.capitalized)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(tx.referenceCode)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                Text("\(tx.isCredit ? "+" : "-")\(cedi(tx.amount))")
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tx.isCredit ? Web.green600 : .primary)
                WebStatusChip(tx.status)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
}
