import SwiftUI
import BoostUpCore

/// Apple-native inset-grouped New Boost modal sheet.
public struct AppleNewBoostSheet: View {
    @Bindable var viewModel: BoostUpViewModel
    let onDismiss: () -> Void
    var initialPlatform: String = "All"
    var initialServiceId: String? = nil
    var initialMode: Int = 0
    var initialPromoId: String? = nil

    @State private var mode: Int = 0 // 0 = Single, 1 = Promos
    @State private var searchText: String = ""
    @State private var showServicePicker: Bool = false
    @State private var showPromoPicker: Bool = false
    @State private var selectedServiceId: String?
    @State private var selectedPromoId: String?
    @State private var linkText: String = ""
    @State private var quantityText: String = ""
    @State private var commentsText: String = ""

    private var filteredServices: [SmmService] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return viewModel.services.filter { svc in
            let matchesPlatform = initialPlatform == "All" || svc.platform.localizedCaseInsensitiveContains(initialPlatform)
            let matchesSearch = q.isEmpty
                || svc.name.localizedCaseInsensitiveContains(q)
                || svc.platform.localizedCaseInsensitiveContains(q)
                || svc.id.localizedCaseInsensitiveContains(q)
            return matchesPlatform && matchesSearch
        }
    }

    private var activeService: SmmService? {
        viewModel.services.first { $0.id == selectedServiceId } ?? filteredServices.first ?? viewModel.services.first
    }

    private var activePromo: PromoPackage? {
        viewModel.promoPackages.first { $0.id == selectedPromoId } ?? viewModel.promoPackages.first
    }

    private var quantityValue: Int {
        Int(quantityText) ?? 0
    }

    private var estimatedCost: Double {
        if mode == 0 {
            return activeService?.calculateCost(quantity: quantityValue) ?? 0.0
        } else {
            return activePromo?.price ?? 0.0
        }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Picker("Order Mode", selection: $mode) {
                        Text("Single").tag(0)
                        Text("Promos").tag(1)
                    }
                    .pickerStyle(.segmented)

                    if mode == 0 {
                        singleSection
                    } else {
                        promoSection
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("New Boost")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onDismiss)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Text(cedi(viewModel.profile?.balance ?? 0.0))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Web.indigo600)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Web.indigo600.opacity(0.12)))
                }
            }
            .safeAreaInset(edge: .bottom) {
                bottomActionBar
            }
            .onAppear {
                mode = initialMode
                if let initialPromoId, selectedPromoId == nil {
                    selectedPromoId = initialPromoId
                }
                if let initialServiceId, selectedServiceId == nil {
                    selectedServiceId = initialServiceId
                }
                if quantityText.isEmpty, let svc = activeService {
                    quantityText = "\(svc.minQuantity)"
                }
            }
        }
    }

    private var singleSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            // SERVICE SECTION
            VStack(alignment: .leading, spacing: 8) {
                Text("SERVICE")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 12)

                VStack(spacing: 0) {
                    // Selected Service Row
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                            showServicePicker.toggle()
                        }
                    } label: {
                        HStack(spacing: 12) {
                            if let svc = activeService {
                                PlatformIcon(platform: svc.platform, serviceName: svc.name, size: 24)
                                    .frame(width: 40, height: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color(.tertiarySystemGroupedBackground))
                                    )
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(svc.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    Text("\(cedi(svc.rate)) / \(svc.effectiveRateUnit) • Min \(svc.minQuantity)")
                                        .font(.system(size: 12))
                                        .foregroundStyle(.secondary)
                                }
                            } else {
                                Text("Select a service")
                                    .font(.system(size: 15))
                                    .foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: showServicePicker ? "chevron.up" : "chevron.down")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(14)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)

                    if showServicePicker {
                        Divider()
                        HStack(spacing: 8) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("Search services...", text: $searchText)
                                .font(.system(size: 15))
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Color(.tertiarySystemGroupedBackground).opacity(0.6))

                        Divider()

                        ScrollView {
                            LazyVStack(spacing: 0) {
                                ForEach(Array(filteredServices.prefix(30).enumerated()), id: \.element.id) { idx, svc in
                                    Button {
                                        selectedServiceId = svc.id
                                        quantityText = "\(svc.minQuantity)"
                                        withAnimation(.easeOut(duration: 0.2)) {
                                            showServicePicker = false
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            PlatformIcon(platform: svc.platform, serviceName: svc.name, size: 20)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(svc.name)
                                                    .font(.system(size: 14, weight: .medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)
                                                Text("\(cedi(svc.rate)) / \(svc.effectiveRateUnit)")
                                                    .font(.system(size: 12))
                                                    .foregroundStyle(.secondary)
                                            }
                                            Spacer()
                                            if activeService?.id == svc.id {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(Web.indigo600)
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    if idx < min(filteredServices.count, 30) - 1 {
                                        Divider().padding(.leading, 44)
                                    }
                                }
                            }
                        }
                        .frame(maxHeight: 220)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }

            // ORDER DETAILS SECTION
            VStack(alignment: .leading, spacing: 8) {
                Text("DETAILS")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.leading, 12)

                VStack(spacing: 0) {
                    HStack(spacing: 10) {
                        Image(systemName: "link")
                            .foregroundStyle(Web.indigo600)
                            .frame(width: 24)
                        TextField("Paste link or @username", text: $linkText)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(size: 15))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 48)

                    Divider().padding(.leading, 48)

                    HStack(spacing: 10) {
                        Image(systemName: "number")
                            .foregroundStyle(Web.indigo600)
                            .frame(width: 24)
                        TextField("Quantity", text: $quantityText)
                            .keyboardType(.numberPad)
                            .font(.system(size: 15, weight: .medium, design: .rounded))
                            .monospacedDigit()
                        if let svc = activeService {
                            Text("\(svc.minQuantity)–\(svc.maxQuantity)")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 48)

                    if activeService?.requiresComments == true {
                        Divider().padding(.leading, 48)
                        TextEditor(text: $commentsText)
                            .font(.system(size: 14))
                            .frame(minHeight: 90)
                            .scrollContentBackground(.hidden)
                            .padding(10)
                    }
                }
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            }

            // SUMMARY
            HStack {
                Text("Estimated Cost")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(cedi(estimatedCost))
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Web.indigo600)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color(.secondarySystemGroupedBackground))
            )

            if let desc = activeService?.description, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("DESCRIPTION")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)
                    Text(desc)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                }
            }
        }
    }

    private var promoSection: some View {
        VStack(alignment: .leading, spacing: 18) {
            if viewModel.promoPackages.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("No Active Promo Packages")
                        .font(.system(size: 16, weight: .semibold))
                    Text("Pull down on Home to refresh available offers.")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 36)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
            } else if let promo = activePromo {
                // PROMO PACKAGE SELECTOR
                VStack(alignment: .leading, spacing: 8) {
                    Text("PROMO PACKAGE")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)

                    VStack(spacing: 0) {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.82)) {
                                showPromoPicker.toggle()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                PlatformIcon(platform: promo.platform, serviceName: promo.name, size: 24)
                                    .frame(width: 40, height: 40)
                                    .background(
                                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                                            .fill(Color(.tertiarySystemGroupedBackground))
                                    )
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(promo.name)
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.primary)
                                        .lineLimit(2)
                                        .multilineTextAlignment(.leading)
                                    HStack(spacing: 6) {
                                        Text(cedi(promo.price))
                                            .font(.system(size: 13, weight: .bold, design: .rounded))
                                            .foregroundStyle(Web.indigo600)
                                        if let qty = promo.quantity {
                                            Text("• Qty \(qty)")
                                                .font(.system(size: 12))
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                }
                                Spacer(minLength: 8)
                                Image(systemName: showPromoPicker ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                            .padding(14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        if showPromoPicker {
                            Divider()
                            VStack(spacing: 0) {
                                ForEach(Array(viewModel.promoPackages.enumerated()), id: \.element.id) { idx, item in
                                    Button {
                                        selectedPromoId = item.id
                                        withAnimation(.easeOut(duration: 0.2)) {
                                            showPromoPicker = false
                                        }
                                    } label: {
                                        HStack(spacing: 10) {
                                            PlatformIcon(platform: item.platform, serviceName: item.name, size: 20)
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.name)
                                                    .font(.system(size: 14, weight: .medium))
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(2)
                                                    .multilineTextAlignment(.leading)
                                                Text(cedi(item.price))
                                                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                                                    .foregroundStyle(Web.indigo600)
                                            }
                                            Spacer()
                                            if promo.id == item.id {
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: 14, weight: .bold))
                                                    .foregroundStyle(Web.indigo600)
                                            }
                                        }
                                        .padding(.horizontal, 14)
                                        .padding(.vertical, 10)
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)

                                    if idx < viewModel.promoPackages.count - 1 {
                                        Divider().padding(.leading, 44)
                                    }
                                }
                            }
                        }
                    }
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                }

                // TARGET LINK
                VStack(alignment: .leading, spacing: 8) {
                    Text("TARGET LINK")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.leading, 12)

                    HStack(spacing: 10) {
                        Image(systemName: "link")
                            .foregroundStyle(Web.indigo600)
                            .frame(width: 24)
                        TextField("Paste link or @username", text: $linkText)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .font(.system(size: 15))
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(Color(.secondarySystemGroupedBackground))
                    )
                }

                // SUMMARY
                HStack {
                    Text("Package Price")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(cedi(promo.price))
                        .font(.system(size: 20, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(Web.indigo600)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )

                if let desc = promo.description, !desc.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("INCLUDED")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 12)
                        Text(desc)
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .padding(14)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(Color(.secondarySystemGroupedBackground))
                            )
                    }
                }
            }
        }
    }

    private var bottomActionBar: some View {
        Button {
            Task {
                if mode == 0, let svc = activeService {
                    let ok = await viewModel.placeSingleOrder(
                        service: svc,
                        link: linkText,
                        quantity: quantityValue,
                        comments: commentsText.isEmpty ? nil : commentsText,
                        dripFeedEnabled: false,
                        dripRuns: 1,
                        dripIntervalMinutes: 30
                    )
                    if ok { onDismiss() }
                } else if mode == 1, let promo = activePromo {
                    let ok = await viewModel.placePromoOrder(promo: promo, link: linkText, quantity: promo.quantity ?? 100)
                    if ok { onDismiss() }
                }
            }
        } label: {
            HStack(spacing: 8) {
                if viewModel.isSubmittingOrder {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Place Order • \(cedi(estimatedCost))")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(Capsule().fill(Web.indigo600))
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(viewModel.isSubmittingOrder)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial)
    }
}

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

    @State private var searchText: String = ""
    @State private var selectedPlatform: String = "All"
    @State private var selectedServiceForOrder: SmmService?

    private func platformPriority(_ name: String) -> Int {
        switch name.lowercased() {
        case let p where p.contains("tiktok"): return 0
        case let p where p.contains("insta"): return 1
        case let p where p.contains("youtube"): return 2
        case let p where p.contains("facebook"): return 3
        case let p where p.contains("telegram"): return 4
        case let p where p.contains("spotify"): return 5
        default: return 99
        }
    }

    private func sortPlatforms(_ list: [String]) -> [String] {
        list.sorted { a, b in
            let pa = platformPriority(a)
            let pb = platformPriority(b)
            if pa != pb { return pa < pb }
            return a.localizedCaseInsensitiveCompare(b) == .orderedAscending
        }
    }

    private var platforms: [String] {
        let unique = sortPlatforms(Array(Set(viewModel.services.map(\.platform))))
        return ["All"] + unique
    }

    private var filteredServices: [SmmService] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return viewModel.services.filter { svc in
            let matchesPlatform = selectedPlatform == "All" || svc.platform.caseInsensitiveCompare(selectedPlatform) == .orderedSame
            let matchesSearch = q.isEmpty
                || svc.name.localizedCaseInsensitiveContains(q)
                || svc.platform.localizedCaseInsensitiveContains(q)
                || svc.id.localizedCaseInsensitiveContains(q)
            return matchesPlatform && matchesSearch
        }
    }

    private var groupedByPlatform: [(platform: String, items: [SmmService])] {
        let dict = Dictionary(grouping: filteredServices, by: \.platform)
        return sortPlatforms(Array(dict.keys)).map { ($0, dict[$0] ?? []) }
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    // Horizontal Platform Filter Pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(platforms, id: \.self) { platform in
                                let active = selectedPlatform == platform
                                Button {
                                    withAnimation(.spring(response: 0.25, dampingFraction: 0.82)) {
                                        selectedPlatform = platform
                                    }
                                } label: {
                                    HStack(spacing: 6) {
                                        if platform != "All" {
                                            PlatformIcon(platform: platform, size: 15)
                                        }
                                        Text(platform)
                                            .font(.system(size: 13, weight: .semibold))
                                    }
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

                    // Results Count
                    Text("\(filteredServices.count) available \(filteredServices.count == 1 ? "service" : "services")")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)

                    if viewModel.isLoadingCatalog && viewModel.services.isEmpty {
                        ProgressView("Loading services...")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 48)
                    } else if filteredServices.isEmpty {
                        VStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 28))
                                .foregroundStyle(.secondary)
                            Text("No Services Found")
                                .font(.system(size: 16, weight: .semibold))
                            Text("Try another platform or search term.")
                                .font(.system(size: 14))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 44)
                        .background(
                            RoundedRectangle(cornerRadius: 20, style: .continuous)
                                .fill(Color(.secondarySystemGroupedBackground))
                        )
                        .padding(.horizontal, 16)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 20) {
                            ForEach(groupedByPlatform, id: \.platform) { group in
                                VStack(alignment: .leading, spacing: 8) {
                                    HStack(spacing: 6) {
                                        PlatformIcon(platform: group.platform, size: 16)
                                        Text(group.platform.uppercased())
                                            .font(.system(size: 12, weight: .semibold))
                                            .foregroundStyle(.secondary)
                                        Spacer()
                                        Text("\(group.items.count)")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(.tertiary)
                                    }
                                    .padding(.horizontal, 28)

                                    VStack(spacing: 0) {
                                        ForEach(Array(group.items.enumerated()), id: \.element.id) { idx, svc in
                                            Button {
                                                selectedServiceForOrder = svc
                                            } label: {
                                                AppleServiceCatalogRow(service: svc)
                                            }
                                            .buttonStyle(.plain)

                                            if idx < group.items.count - 1 {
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
                        }
                    }
                }
                .padding(.top, 6)
                .padding(.bottom, 110)
            }
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Services")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $searchText, prompt: "Search services or platforms")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: onNavigateToWallet) {
                        Text(cedi(viewModel.profile?.balance ?? 0.0))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(Web.indigo600)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(Capsule().fill(Web.indigo600.opacity(0.12)))
                    }
                    .buttonStyle(.plain)
                }
            }
            .refreshable {
                await viewModel.refreshCatalog()
            }
            .task {
                if viewModel.services.isEmpty {
                    await viewModel.refreshCatalog()
                }
            }
            .sheet(item: $selectedServiceForOrder) { svc in
                AppleNewBoostSheet(
                    viewModel: viewModel,
                    onDismiss: { selectedServiceForOrder = nil },
                    initialServiceId: svc.id
                )
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
            }
        }
    }
}

private struct AppleServiceCatalogRow: View {
    let service: SmmService

    var body: some View {
        HStack(spacing: 12) {
            PlatformIcon(platform: service.platform, serviceName: service.name, size: 22)
                .frame(width: 40, height: 40)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(.tertiarySystemGroupedBackground))
                )

            VStack(alignment: .leading, spacing: 3) {
                Text(service.name)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                HStack(spacing: 6) {
                    Text("Min \(service.minQuantity) • Max \(service.maxQuantity)")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                    if service.refillEnabled == true {
                        Text("Refill")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(Web.green700)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Web.green100))
                    }
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(cedi(service.rate))
                    .font(.system(size: 15, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Web.indigo600)
                Text("per \(service.effectiveRateUnit == 1000 ? "1K" : "\(service.effectiveRateUnit)")")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Image(systemName: "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
