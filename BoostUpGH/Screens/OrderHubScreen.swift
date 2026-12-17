import SwiftUI
import BoostUpCore

/// Reusable "Place New Order" card mirroring DashboardOrderForm.jsx.
public struct PlaceNewOrderCard: View {
    @Bindable var viewModel: BoostUpViewModel

    @State private var mode: Int = 0 // 0 = Single, 1 = Promos, 2 = Mass
    @State private var searchText: String = ""
    @State private var showDropdown: Bool = false
    @State private var selectedServiceId: String?
    @State private var selectedPromoId: String?
    @State private var linkText: String = ""
    @State private var quantityText: String = ""
    @State private var commentsText: String = ""
    @State private var massInput: String = ""

    private var filteredServices: [SmmService] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return viewModel.services }
        return viewModel.services.filter {
            $0.name.localizedCaseInsensitiveContains(q)
                || $0.platform.localizedCaseInsensitiveContains(q)
                || $0.id.localizedCaseInsensitiveContains(q)
        }
    }

    private var activeService: SmmService? {
        viewModel.services.first { $0.id == selectedServiceId } ?? filteredServices.first
    }

    private var activePromo: PromoPackage? {
        viewModel.promoPackages.first { $0.id == selectedPromoId } ?? viewModel.promoPackages.first
    }

    public var body: some View {
        WebCard(padding: 20) {
            VStack(alignment: .leading, spacing: 16) {
                Text("Place New Order")
                    .font(WebFont.xlBold)
                    .foregroundStyle(Web.gray900)

                if !viewModel.promoPackages.isEmpty || mode != 0 {
                    WebSegmentToggle(options: ["Single", "Promos", "Mass"], selection: $mode)
                }

                if mode == 0 {
                    singleOrderForm
                } else if mode == 1 {
                    promoOrderForm
                } else {
                    massOrderForm
                }
            }
        }
    }

    private var singleOrderForm: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Service Search + Inline Dropdown
            VStack(alignment: .leading, spacing: 6) {
                WebLabel("Service")
                WebTextField("Search services...", text: $searchText, leadingIcon: "magnifyingglass")
                    .onChange(of: searchText) { _, _ in showDropdown = true }
                    .onTapGesture { showDropdown = true }

                if showDropdown && !filteredServices.isEmpty {
                    ScrollView {
                        LazyVStack(spacing: 2) {
                            ForEach(filteredServices.prefix(30)) { svc in
                                Button {
                                    selectedServiceId = svc.id
                                    searchText = svc.name
                                    if quantityText.isEmpty { quantityText = "\(svc.minQuantity)" }
                                    showDropdown = false
                                } label: {
                                    HStack(spacing: 10) {
                                        PlatformIcon(platform: svc.platform, serviceName: svc.name, size: 26)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(svc.name)
                                                .font(WebFont.smMedium)
                                                .foregroundStyle(Web.gray900)
                                                .lineLimit(2)
                                                .multilineTextAlignment(.leading)
                                            Text("\(cedi(svc.rate)) / \(svc.effectiveRateUnit) • Min \(svc.minQuantity)")
                                                .font(WebFont.xs)
                                                .foregroundStyle(Web.gray500)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 8)
                                    .background(RoundedRectangle(cornerRadius: 6).fill(selectedServiceId == svc.id ? Web.indigo50 : .clear))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(4)
                    }
                    .frame(maxHeight: 220)
                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                    .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
                }

                // Selected Service Indigo Summary Box
                if let svc = activeService {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 10) {
                            PlatformIcon(platform: svc.platform, serviceName: svc.name, size: 28)
                            Text(svc.name)
                                .font(WebFont.smMedium)
                                .foregroundStyle(Web.gray900)
                                .lineLimit(2)
                        }
                        Text("\(cedi(svc.rate)) per \(svc.effectiveRateUnit) • Min: \(svc.minQuantity) • Max: \(svc.maxQuantity)")
                            .font(WebFont.xs)
                            .foregroundStyle(Web.gray600)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo50))
                    .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.indigo200, lineWidth: 1))
                }
            }

            // Link
            VStack(alignment: .leading, spacing: 6) {
                WebLabel("Link")
                WebTextField("https://...", text: $linkText, keyboard: .URL)
            }

            // Quantity
            VStack(alignment: .leading, spacing: 6) {
                WebLabel("Quantity")
                WebTextField("Enter quantity", text: $quantityText, keyboard: .numberPad)
            }

            // Optional Comments
            if activeService?.requiresComments == true {
                VStack(alignment: .leading, spacing: 6) {
                    WebLabel("Comments (One comment per line)")
                    WebTextArea(text: $commentsText, placeholder: "Enter one comment per line...")
                }
            }

            // Estimated Cost Panel (bg-indigo-50 border-indigo-200)
            let qty = Int(quantityText) ?? 0
            let estCost = activeService?.calculateCost(quantity: qty) ?? 0.0
            VStack(alignment: .leading, spacing: 2) {
                Text("Estimated Cost")
                    .font(WebFont.xs)
                    .foregroundStyle(Web.gray600)
                Text(cedi(estCost))
                    .font(WebFont.x2lBold.monospacedDigit())
                    .foregroundStyle(Web.indigo600)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo50))
            .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.indigo200, lineWidth: 1))

            Button {
                guard let svc = activeService else { return }
                Task {
                    let ok = await viewModel.placeSingleOrder(
                        service: svc,
                        link: linkText,
                        quantity: qty,
                        comments: commentsText.isEmpty ? nil : commentsText,
                        dripFeedEnabled: false,
                        dripRuns: 1,
                        dripIntervalMinutes: 30
                    )
                    if ok {
                        linkText = ""
                        commentsText = ""
                    }
                }
            } label: {
                if viewModel.isSubmittingOrder {
                    ProgressView().tint(.white)
                } else {
                    Text("Place Order")
                }
            }
            .buttonStyle(WebPrimaryButtonStyle())
            .disabled(viewModel.isSubmittingOrder || activeService == nil)

            if let desc = activeService?.description, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Description")
                        .font(WebFont.smMedium)
                        .foregroundStyle(Web.gray900)
                    Text(desc)
                        .font(WebFont.xs)
                        .foregroundStyle(Web.gray700)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.gray50))
                .overlay(RoundedRectangle(cornerRadius: Web.radius).stroke(Web.gray200, lineWidth: 1))
            }
        }
    }

    private var promoOrderForm: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let promo = activePromo {
                Picker("Promo Package", selection: Binding(
                    get: { promo.id },
                    set: { selectedPromoId = $0 }
                )) {
                    ForEach(viewModel.promoPackages) { p in
                        Text("\(p.name) — \(cedi(p.price))").tag(p.id)
                    }
                }
                .pickerStyle(.menu)

                VStack(alignment: .leading, spacing: 6) {
                    WebLabel("Link")
                    WebTextField("https://...", text: $linkText, keyboard: .URL)
                }

                Button("Order Promo (\(cedi(promo.price)))") {
                    Task {
                        let ok = await viewModel.placePromoOrder(promo: promo, link: linkText, quantity: promo.quantity ?? 100)
                        if ok { linkText = "" }
                    }
                }
                .buttonStyle(WebPrimaryButtonStyle())
                .disabled(viewModel.isSubmittingOrder)
            } else {
                WebEmptyState(icon: "tag", title: "No promo packages active")
            }
        }
    }

    private var massOrderForm: some View {
        let parsed = SecurityValidators.parseMassOrders(input: massInput, services: viewModel.services)
        let validLines = parsed.filter { $0.error == nil }
        let total = validLines.reduce(0.0) { $0 + $1.estimatedCost }

        return VStack(alignment: .leading, spacing: 12) {
            Text("Format: service_id | link | quantity")
                .font(WebFont.mono)
                .foregroundStyle(Web.gray500)
            WebTextArea(text: $massInput, placeholder: "101 | https://vm.tiktok.com/... | 1000")
            HStack {
                Text("\(validLines.count)/\(parsed.count) valid lines")
                    .font(WebFont.xsMedium)
                    .foregroundStyle(Web.gray600)
                Spacer()
                Text(cedi(total))
                    .font(WebFont.smSemibold.monospacedDigit())
                    .foregroundStyle(Web.indigo600)
            }
            Button("Submit \(validLines.count) Mass Orders") {
                Task { await viewModel.submitMassOrders(lines: validLines) }
            }
            .buttonStyle(WebPrimaryButtonStyle())
            .disabled(validLines.isEmpty || viewModel.isSubmittingOrder)
        }
    }
}

public struct OrderHubScreen: View {
    @Bindable var viewModel: BoostUpViewModel
    let onNavigateToWallet: () -> Void

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Services & New Order")
                        .font(WebFont.xlBold)
                        .foregroundStyle(Web.gray900)
                    Spacer()
                    Button(action: onNavigateToWallet) {
                        Text(cedi(viewModel.profile?.balance ?? 0.0))
                            .font(WebFont.smSemibold.monospacedDigit())
                            .foregroundStyle(Web.indigo600)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(RoundedRectangle(cornerRadius: Web.radius).fill(Web.indigo50))
                    }
                    .buttonStyle(.plain)
                }

                PlaceNewOrderCard(viewModel: viewModel)
            }
            .padding(16)
        }
        .background(Web.gray50)
        .refreshable {
            await viewModel.refreshCatalog()
        }
    }
}
