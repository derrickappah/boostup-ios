import SwiftUI
import BoostUpCore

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

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text("Transactions")
                        .font(WebFont.xlBold)
                        .foregroundStyle(Web.gray900)
                    Spacer()
                    Button {
                        Task { await viewModel.verifyPendingDepositsNow() }
                    } label: {
                        Label("Verify Pending", systemImage: "checkmark.shield")
                            .font(WebFont.xsMedium)
                            .foregroundStyle(Web.indigo600)
                    }
                }

                DepositHereCard(viewModel: viewModel)

                WebCard(padding: 18) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Transaction History")
                            .font(WebFont.xlBold)
                            .foregroundStyle(Web.gray900)

                        if viewModel.transactions.isEmpty {
                            WebEmptyState(icon: "doc.text", title: "No transactions yet")
                        } else {
                            VStack(spacing: 8) {
                                ForEach(viewModel.transactions) { tx in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 4) {
                                            Text(tx.type.capitalized)
                                                .font(WebFont.smMedium)
                                                .foregroundStyle(Web.gray900)
                                            WebIdChip(tx.referenceCode)
                                        }
                                        Spacer()
                                        VStack(alignment: .trailing, spacing: 4) {
                                            Text("\(tx.isCredit ? "+" : "-")\(cedi(tx.amount))")
                                                .font(WebFont.smSemibold.monospacedDigit())
                                                .foregroundStyle(tx.isCredit ? Web.green600 : Web.red600)
                                            WebStatusChip(tx.status)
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
            }
            .padding(16)
        }
        .background(Web.gray50)
        .refreshable {
            await viewModel.refreshProfileAndWallet()
        }
    }
}
