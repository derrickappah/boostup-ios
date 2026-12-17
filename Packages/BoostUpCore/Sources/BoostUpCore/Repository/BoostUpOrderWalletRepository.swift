import Foundation

public final class BoostUpOrderWalletRepository: Sendable {
    private let auth: BoostUpAuthRepository

    public init(auth: BoostUpAuthRepository) {
        self.auth = auth
    }

    public func fetchServices(isSellerOrAdmin: Bool) async throws -> [SmmService] {
        let session = try await auth.getValidSession()
        let primarySelect = "id,name,description,platform,rate,rate_unit,min_quantity,max_quantity,service_type,enabled,is_combo,seller_only,display_order"
        let fallbackSelect = "id,name,description,platform,rate,min_quantity,max_quantity,service_type,enabled,is_combo,display_order"

        var res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/services?enabled=eq.true&select=\(primarySelect)&order=display_order.asc.nullslast,created_at.desc",
            headers: auth.supabaseHeaders(session: session)
        )
        if !res.isSuccessful && res.code == 400 {
            res = try await auth.client.get(
                url: "\(session.supabaseUrl)/rest/v1/services?enabled=eq.true&select=\(fallbackSelect)&order=display_order.asc.nullslast",
                headers: auth.supabaseHeaders(session: session)
            )
        }
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load services"))
        }
        let list = auth.client.parseList(SmmService.self, from: res.body)
        return isSellerOrAdmin ? list : list.filter { $0.sellerOnly != true }
    }

    public func fetchPromoPackages() async throws -> [PromoPackage] {
        let session = try await auth.getValidSession()
        let url = "\(session.supabaseUrl)/rest/v1/promotion_packages?enabled=eq.true&select=id,name,description,platform,price,quantity,enabled&order=display_order.asc.nullslast,created_at.desc"
        let res = try await auth.client.get(url: url, headers: auth.supabaseHeaders(session: session))
        guard res.isSuccessful else { return [] }
        return auth.client.parseList(PromoPackage.self, from: res.body)
    }

    public func placeSingleOrder(
        service: SmmService,
        rawLink: String,
        quantity: Int,
        comments: String? = nil,
        dripFeedEnabled: Bool = false,
        dripRuns: Int = 1,
        dripIntervalMinutes: Int = 30
    ) async throws -> String {
        let session = try await auth.getValidSession()
        let sanitized = SecurityValidators.sanitizeOrderLink(rawLink)
        guard let cleanLink = sanitized.link, sanitized.error == nil else {
            throw ApiError(statusCode: 400, message: sanitized.error ?? "Invalid link")
        }
        guard quantity >= service.minQuantity && quantity <= service.maxQuantity else {
            throw ApiError(statusCode: 400, message: "Quantity must be between \(service.minQuantity) and \(service.maxQuantity).")
        }
        if service.requiresComments && (comments?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true) {
            throw ApiError(statusCode: 400, message: "This service requires custom comments (one per line).")
        }

        let runsToSubmit = dripFeedEnabled ? min(max(dripRuns, 1), 20) : 1
        var successCount = 0
        var lastError: String?

        for runIndex in 1...runsToSubmit {
            let cost = service.calculateCost(quantity: quantity, runs: 1)
            var payload: [String: Any] = [
                "service_id": service.id,
                "link": cleanLink,
                "quantity": quantity,
                "total_cost": cost
            ]
            if let comments, !comments.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                payload["comments"] = comments.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if dripFeedEnabled {
                payload["drip_feed"] = true
                payload["runs"] = runsToSubmit
                payload["interval"] = dripIntervalMinutes
            }

            let res = try await auth.client.postJson(
                url: "\(session.baseUrl)/api/order/create",
                jsonBody: payload,
                headers: auth.vercelHeaders(session: session)
            )
            if res.isSuccessful {
                successCount += 1
            } else {
                lastError = auth.client.extractErrorMessage(res, fallback: "Order failed")
                break
            }
            if runIndex < runsToSubmit {
                try? await Task.sleep(nanoseconds: 350_000_000)
            }
        }

        if successCount == 0 {
            throw ApiError(statusCode: 400, message: lastError ?? "Order submission failed.")
        }
        if runsToSubmit > 1 {
            return "Submitted \(successCount)/\(runsToSubmit) drip-feed runs for \(service.name)."
        }
        return "Order placed for \(service.name)!"
    }

    public func placePromoPackageOrder(
        promo: PromoPackage,
        rawLink: String,
        quantity: Int
    ) async throws -> String {
        let session = try await auth.getValidSession()
        let sanitized = SecurityValidators.sanitizeOrderLink(rawLink)
        guard let cleanLink = sanitized.link, sanitized.error == nil else {
            throw ApiError(statusCode: 400, message: sanitized.error ?? "Invalid link")
        }
        let effectiveQty = quantity > 0 ? quantity : (promo.quantity ?? promo.minQuantity ?? 100)
        let payload: [String: Any] = [
            "package_id": promo.id,
            "link": cleanLink,
            "quantity": effectiveQty,
            "total_cost": promo.price
        ]

        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/order/create",
            jsonBody: payload,
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Package order failed"))
        }
        return "Promo package '\(promo.name)' ordered!"
    }

    public func submitMassOrders(validLines: [MassOrderParsedLine]) async -> [MassOrderExecutionResult] {
        var results: [MassOrderExecutionResult] = []
        for line in validLines {
            guard let svc = line.matchedService, line.error == nil else {
                results.append(MassOrderExecutionResult(
                    lineNumber: line.lineNumber,
                    serviceName: line.matchedService?.name ?? line.serviceIdQuery,
                    success: false,
                    message: line.error ?? "Invalid line"
                ))
                continue
            }
            do {
                let message = try await placeSingleOrder(service: svc, rawLink: line.link, quantity: line.quantity)
                results.append(MassOrderExecutionResult(lineNumber: line.lineNumber, serviceName: svc.name, success: true, message: message))
            } catch {
                results.append(MassOrderExecutionResult(lineNumber: line.lineNumber, serviceName: svc.name, success: false, message: error.localizedDescription))
            }
            try? await Task.sleep(nanoseconds: 250_000_000)
        }
        return results
    }

    public func fetchMyOrders() async throws -> [OrderRecord] {
        let session = try await auth.getValidSession()
        let uid = session.userId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? session.userId
        let rawSelect = "id,user_id,service_id,promotion_package_id,link,quantity,total_cost,status,start_count,remains,refund_status,created_at,services(id,name,platform,refill_enabled,cancel_enabled),promotion_packages(id,name,platform)"
        let select = rawSelect.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawSelect

        let pageSize = 1000
        var offset = 0
        var allOrders: [OrderRecord] = []

        while true {
            let url = "\(session.supabaseUrl)/rest/v1/orders?user_id=eq.\(uid)&select=\(select)&order=created_at.desc&limit=\(pageSize)&offset=\(offset)"
            let res = try await auth.client.get(url: url, headers: auth.supabaseHeaders(session: session))
            if !res.isSuccessful {
                if !allOrders.isEmpty { break }
                throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load orders"))
            }
            let batch = auth.client.parseList(OrderRecord.self, from: res.body)
            allOrders.append(contentsOf: batch)
            if batch.count < pageSize { break }
            offset += pageSize
        }

        return allOrders
    }

    public func syncOrdersStatus(orderIds: [String]) async throws -> String {
        let session = try await auth.getValidSession()
        var payload: [String: Any] = [:]
        if !orderIds.isEmpty {
            payload["order_ids"] = Array(orderIds.prefix(50))
        }
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/check-orders-status",
            jsonBody: payload,
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Status sync failed"))
        }
        return "Order statuses synced with providers."
    }

    public func cancelOrder(orderId: String) async throws -> String {
        let session = try await auth.getValidSession()
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/order/cancel",
            jsonBody: ["order_id": orderId],
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Cancel request failed"))
        }
        if let data = res.body.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let msg = dict["message"] as? String, !msg.isEmpty {
            return msg
        }
        return "Cancellation request sent. Status & refund will update on sync."
    }

    public func fetchPaymentConfig() async throws -> PaymentConfig {
        let session = try await auth.getValidSession()
        let res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/app_settings?select=key,value",
            headers: auth.supabaseHeaders(session: session)
        )
        var map: [String: String] = [:]
        if res.isSuccessful {
            for row in auth.client.parseList(AppSettingRow.self, from: res.body) {
                map[row.key] = row.value ?? ""
            }
        }

        func isEnabled(_ key: String, defaultValue: Bool) -> Bool {
            guard let raw = map["payment_method_\(key)_enabled"] else { return defaultValue }
            return raw.caseInsensitiveCompare("true") == .orderedSame || raw == "1"
        }

        func minFor(_ key: String, fallback: Double) -> Double {
            Double(map["payment_method_\(key)_min_deposit"] ?? "") ?? fallback
        }

        let allGateways: [String: PaymentGatewayOption] = [
            "bachs": PaymentGatewayOption(
                id: "bachs", label: "Bachs Pay (MoMo & Card)",
                subtitle: "Instant Ghana Mobile Money & Card checkout",
                minDeposit: minFor("bachs", fallback: 1.0), maxDeposit: 10000.0,
                convenienceFeeNote: "GH₵ 0.50 checkout fee; full amount credited"
            ),
            "expresspay": PaymentGatewayOption(
                id: "expresspay", label: "expressPay",
                subtitle: "MTN MoMo, Telecel Cash, AT Money & Visa/Mastercard",
                minDeposit: minFor("expresspay", fallback: 1.0), maxDeposit: 5000.0,
                convenienceFeeNote: "GH₵ 0.50 checkout fee; full amount credited"
            ),
            "moolre_web": PaymentGatewayOption(
                id: "moolre_web", label: "Moolre Web Checkout",
                subtitle: "Fast Mobile Money hosted checkout",
                minDeposit: minFor("moolre_web", fallback: 1.0), maxDeposit: 1000.0
            ),
            "hubtel": PaymentGatewayOption(
                id: "hubtel", label: "Hubtel Checkout",
                subtitle: "Hubtel Mobile Money & Card redirect",
                minDeposit: minFor("hubtel", fallback: 1.0), maxDeposit: 5000.0
            ),
            "korapay_ghs": PaymentGatewayOption(
                id: "korapay_ghs", label: "KoraPay (GHS)",
                subtitle: "Pay directly in Ghanaian Cedis",
                minDeposit: minFor("korapay_ghs", fallback: 1.0), maxDeposit: 50000.0, currency: "GHS"
            ),
            "korapay_ngn": PaymentGatewayOption(
                id: "korapay_ngn", label: "KoraPay (NGN -> GHS)",
                subtitle: "Pay in Naira, auto-credited in GH₵",
                minDeposit: minFor("korapay_ngn", fallback: 1.0), maxDeposit: 50000.0, currency: "NGN"
            ),
            "paystack": PaymentGatewayOption(
                id: "paystack", label: "Paystack",
                subtitle: "Card & Mobile Money via Paystack",
                minDeposit: minFor("paystack", fallback: 10.0), maxDeposit: 10000.0
            )
        ]

        let defaultOrder = ["bachs", "expresspay", "moolre_web", "hubtel", "korapay_ghs", "korapay_ngn", "paystack"]
        var order = defaultOrder
        if let raw = map["payment_methods_order"],
           let data = raw.data(using: .utf8),
           let parsedOrder = try? JSONSerialization.jsonObject(with: data) as? [String] {
            let filtered = parsedOrder.filter { allGateways[$0] != nil }
            if !filtered.isEmpty { order = filtered }
        }

        let defaultEnabledSet: Set<String> = ["bachs", "expresspay", "moolre_web"]
        var enabledList: [PaymentGatewayOption] = order.compactMap { id in
            let enabled: Bool
            switch id {
            case "korapay_ghs": enabled = isEnabled("korapay_ghs", defaultValue: false) || isEnabled("korapay", defaultValue: false)
            case "korapay_ngn": enabled = isEnabled("korapay_ngn", defaultValue: false)
            default: enabled = isEnabled(id, defaultValue: defaultEnabledSet.contains(id))
            }
            return enabled ? allGateways[id] : nil
        }

        if enabledList.isEmpty {
            enabledList = ["bachs", "expresspay", "moolre_web"].compactMap { allGateways[$0] }
        }

        let whatsapp = map["whatsapp_number"].flatMap { $0.isEmpty ? nil : $0 } ?? "0500861771"
        let support = map["support_phone_number"].flatMap { $0.isEmpty ? nil : $0 } ?? "0500861771"
        return PaymentConfig(gateways: enabledList, whatsappNumber: whatsapp, supportPhone: support)
    }

    public func fetchTransactions() async throws -> [TransactionRecord] {
        let session = try await auth.getValidSession()
        let uid = session.userId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? session.userId
        let rawSelect = "id,user_id,type,amount,status,deposit_method,paystack_reference,korapay_reference,moolre_reference,manual_reference,client_reference,description,created_at"
        let select = rawSelect.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawSelect
        let url = "\(session.supabaseUrl)/rest/v1/transactions?user_id=eq.\(uid)&select=\(select)&order=created_at.desc&limit=100"
        let res = try await auth.client.get(url: url, headers: auth.supabaseHeaders(session: session))
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load transactions"))
        }
        return auth.client.parseList(TransactionRecord.self, from: res.body)
    }

    public func initiateWebCheckout(
        gateway: PaymentGatewayOption,
        amount: Double,
        email: String?,
        phoneNumber: String?
    ) async throws -> CheckoutLaunchResult {
        let session = try await auth.getValidSession()
        guard amount >= gateway.minDeposit else {
            throw ApiError(statusCode: 400, message: "Minimum deposit for \(gateway.label) is \(SecurityValidators.formatGhs(gateway.minDeposit)).")
        }
        guard amount <= gateway.maxDeposit else {
            throw ApiError(statusCode: 400, message: "Maximum deposit for \(gateway.label) is \(SecurityValidators.formatGhs(gateway.maxDeposit)).")
        }

        let normalizedPhone = SecurityValidators.normalizeGhanaPhone(phoneNumber ?? "")
        let baseUrl = session.baseUrl

        let endpoint: String
        let payload: [String: Any]

        switch gateway.id {
        case "bachs":
            endpoint = "\(baseUrl)/api/bachs-init"
            payload = ["amount": amount, "phone_number": normalizedPhone]
        case "expresspay":
            endpoint = "\(baseUrl)/api/expresspay-init"
            payload = ["amount": amount, "phone_number": normalizedPhone]
        case "hubtel":
            endpoint = "\(baseUrl)/api/payments/hubtel/initiate"
            payload = ["amount": amount, "description": "BoostUp GH Wallet Top-up"]
        case "korapay_ghs", "korapay_ngn":
            endpoint = "\(baseUrl)/api/payments/korapay/initiate"
            payload = ["amount": amount, "currency": gateway.currency, "description": "BoostUp GH Wallet Top-up"]
        case "moolre_web":
            let initRes = try await auth.client.postJson(
                url: "\(baseUrl)/api/initiate-secure-deposit",
                jsonBody: ["amount": amount, "method": "moolre_web"],
                headers: auth.vercelHeaders(session: session)
            )
            if !initRes.isSuccessful {
                throw ApiError(statusCode: initRes.code, message: auth.client.extractErrorMessage(initRes, fallback: "Deposit initialization failed"))
            }
            let initDict = initRes.body.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
            let txObj = initDict?["transaction"] as? [String: Any]
            let txId = (txObj?["id"] as? String) ?? (initDict?["transaction_id"] as? String) ?? ""
            let externalRef = (initDict?["reference"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "MOOLRE-\(txId.prefix(12))"
            endpoint = "\(baseUrl)/api/moolre-web-init"
            payload = [
                "amount": amount,
                "email": email ?? "member@boostupgh.com",
                "externalref": externalRef,
                "transaction_id": txId,
                "redirecturl": "\(baseUrl)/payment/callback"
            ]
        default:
            endpoint = "\(baseUrl)/api/initiate-secure-deposit"
            payload = ["amount": amount, "method": gateway.id]
        }

        let res = try await auth.client.postJson(url: endpoint, jsonBody: payload, headers: auth.vercelHeaders(session: session))
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Checkout initialization failed"))
        }

        guard let data = res.body.data(using: .utf8),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw ApiError(statusCode: 500, message: "Unexpected response from payment server.")
        }

        let nested = dict["data"] as? [String: Any]
        let candidates: [String?] = [
            dict["checkout_url"] as? String,
            dict["checkoutUrl"] as? String,
            dict["payment_link"] as? String,
            dict["authorization_url"] as? String,
            dict["url"] as? String,
            nested?["checkout_url"] as? String,
            nested?["checkoutUrl"] as? String,
            nested?["authorization_url"] as? String
        ]
        let rawUrl = candidates.compactMap { $0 }.first { !$0.isEmpty && $0 != "null" }

        guard let safeUrl = SecurityValidators.validateCheckoutUrl(rawUrl) else {
            throw ApiError(
                statusCode: 500,
                message: "Payment server did not return a valid HTTPS checkout link. Open boostupgh.com/dashboard to complete payment."
            )
        }

        let ref = (dict["reference"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            ?? (dict["checkout_id"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        return CheckoutLaunchResult(
            checkoutUrl: safeUrl,
            reference: ref,
            message: "Opening \(gateway.label) secure checkout..."
        )
    }

    public func verifyPendingPayments() async throws {
        let session = try await auth.getValidSession()
        _ = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/verify-pending-payments",
            jsonBody: [:],
            headers: auth.vercelHeaders(session: session)
        )
    }
}
