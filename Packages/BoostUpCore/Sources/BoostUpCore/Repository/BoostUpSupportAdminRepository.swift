import Foundation

public final class BoostUpSupportAdminRepository: Sendable {
    private let auth: BoostUpAuthRepository

    public init(auth: BoostUpAuthRepository) {
        self.auth = auth
    }

    // MARK: - Support & FAQs

    public func fetchFaqs() async throws -> [FaqItem] {
        let session = try await auth.getValidSession()
        let select = "id,question,answer,order"
        var res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/faqs?published=eq.true&select=\(select)&order=order.asc",
            headers: auth.supabaseHeaders(session: session)
        )
        if !res.isSuccessful {
            res = try await auth.client.get(
                url: "\(session.supabaseUrl)/rest/v1/faqs?select=\(select)&order=order.asc",
                headers: auth.supabaseHeaders(session: session)
            )
        }
        guard res.isSuccessful else { return [] }
        return auth.client.parseList(FaqItem.self, from: res.body)
    }

    public func getOrCreateConversation() async throws -> SupportConversation {
        let session = try await auth.getValidSession()
        let uid = session.userId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? session.userId
        let select = "id,user_id,status,subject,priority,created_at,last_message_at"
        let existingRes = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/conversations?user_id=eq.\(uid)&select=\(select)&order=last_message_at.desc.nullslast&limit=1",
            headers: auth.supabaseHeaders(session: session)
        )
        if existingRes.isSuccessful,
           let found = auth.client.parseList(SupportConversation.self, from: existingRes.body).first {
            return found
        }

        let createRes = try await auth.client.postJson(
            url: "\(session.supabaseUrl)/rest/v1/conversations?select=\(select)",
            jsonBody: [
                "user_id": session.userId,
                "status": "open",
                "subject": "Live Support Chat"
            ],
            headers: auth.supabaseHeaders(session: session, prefer: "return=representation")
        )
        if !createRes.isSuccessful {
            throw ApiError(statusCode: createRes.code, message: auth.client.extractErrorMessage(createRes, fallback: "Could not start support chat"))
        }
        guard let created = auth.client.parseList(SupportConversation.self, from: createRes.body).first else {
            throw ApiError(statusCode: 500, message: "Failed to initialize support conversation.")
        }
        return created
    }

    public func fetchMessages(conversationId: String) async throws -> [SupportMessage] {
        let session = try await auth.getValidSession()
        let cid = conversationId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? conversationId
        let select = "id,conversation_id,ticket_id,sender_id,sender_role,content,created_at"
        let res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/messages?conversation_id=eq.\(cid)&select=\(select)&order=created_at.asc&limit=150",
            headers: auth.supabaseHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load messages"))
        }
        return auth.client.parseList(SupportMessage.self, from: res.body)
    }

    public func sendMessage(conversationId: String, content: String, senderRole: String = "user") async throws -> SupportMessage {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ApiError(statusCode: 400, message: "Message cannot be empty.")
        }
        let session = try await auth.getValidSession()
        let select = "id,conversation_id,ticket_id,sender_id,sender_role,content,created_at"
        let res = try await auth.client.postJson(
            url: "\(session.supabaseUrl)/rest/v1/messages?select=\(select)",
            jsonBody: [
                "conversation_id": conversationId,
                "sender_id": session.userId,
                "sender_role": senderRole,
                "content": trimmed
            ],
            headers: auth.supabaseHeaders(session: session, prefer: "return=representation")
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to send message"))
        }
        return auth.client.parseList(SupportMessage.self, from: res.body).first
            ?? SupportMessage(
                id: UUID().uuidString,
                conversationId: conversationId,
                senderId: session.userId,
                senderRole: senderRole,
                content: trimmed
            )
    }

    public func fetchMyTickets() async throws -> [SupportTicket] {
        let session = try await auth.getValidSession()
        let uid = session.userId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? session.userId
        let select = "id,user_id,category,subcategory,order_id,status,created_at,updated_at"
        let res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/tickets?user_id=eq.\(uid)&select=\(select)&order=created_at.desc&limit=50",
            headers: auth.supabaseHeaders(session: session)
        )
        guard res.isSuccessful else { return [] }
        return auth.client.parseList(SupportTicket.self, from: res.body)
    }

    public func createSupportTicket(
        category: String,
        subcategory: String,
        orderId: String?,
        message: String
    ) async throws -> SupportTicket {
        let trimmedMsg = message.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedMsg.count >= 5 else {
            throw ApiError(statusCode: 400, message: "Please describe your issue in at least 5 characters.")
        }
        let session = try await auth.getValidSession()
        let select = "id,user_id,category,subcategory,order_id,status,created_at,updated_at"
        var body: [String: Any] = [
            "user_id": session.userId,
            "category": category,
            "subcategory": subcategory,
            "status": "open"
        ]
        if let orderId, !orderId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["order_id"] = orderId.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let res = try await auth.client.postJson(
            url: "\(session.supabaseUrl)/rest/v1/tickets?select=\(select)",
            jsonBody: body,
            headers: auth.supabaseHeaders(session: session, prefer: "return=representation")
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to create ticket"))
        }
        guard let created = auth.client.parseList(SupportTicket.self, from: res.body).first else {
            throw ApiError(statusCode: 500, message: "Ticket created but response was empty.")
        }

        if let conv = try? await getOrCreateConversation() {
            let prefix = "[\(category.uppercased())]"
            let orderPart = (orderId?.isEmpty == false) ? " Order #\(orderId!): " : " "
            _ = try? await auth.client.postJson(
                url: "\(session.supabaseUrl)/rest/v1/messages",
                jsonBody: [
                    "ticket_id": created.id,
                    "conversation_id": conv.id,
                    "sender_id": session.userId,
                    "sender_role": "user",
                    "content": "\(prefix)\(orderPart)\(trimmedMsg)"
                ],
                headers: auth.supabaseHeaders(session: session)
            )
        }
        return created
    }

    // MARK: - Admin Console

    public func fetchAdminStats(daysBack: Int? = nil) async throws -> AdminDashboardStats {
        let session = try await auth.getValidSession()
        var body: [String: Any] = [:]
        if let daysBack {
            let now = Date()
            let start = now.addingTimeInterval(-Double(daysBack) * 86400.0)
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            body["dateRangeStart"] = formatter.string(from: start)
            body["dateRangeEnd"] = formatter.string(from: now)
        }
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/admin/dashboard-stats",
            jsonBody: body,
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load admin stats"))
        }
        let obj = res.body.data(using: .utf8).flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] } ?? [:]
        let root = (obj["stats"] as? [String: Any]) ?? (obj["data"] as? [String: Any]) ?? obj

        func dbl(_ k1: String, _ k2: String) -> Double {
            if let v = root[k1] as? Double { return v }
            if let v = root[k1] as? Int { return Double(v) }
            if let v = root[k2] as? Double { return v }
            if let v = root[k2] as? Int { return Double(v) }
            return 0.0
        }
        func intVal(_ k1: String, _ k2: String) -> Int {
            (root[k1] as? Int) ?? (root[k2] as? Int) ?? 0
        }

        return AdminDashboardStats(
            totalRevenue: dbl("total_revenue", "totalRevenue"),
            totalDeposits: dbl("total_deposits", "totalDeposits"),
            totalOrders: intVal("total_orders", "totalOrders"),
            pendingOrders: intVal("pending_orders", "pendingOrders"),
            completedOrders: intVal("completed_orders", "completedOrders"),
            totalUsers: intVal("total_users", "totalUsers"),
            activeUsers: intVal("active_users", "activeUsers"),
            openTickets: intVal("open_tickets", "openTickets")
        )
    }

    public func fetchAdminOrders(statusFilter: String = "all", search: String = "") async throws -> [OrderRecord] {
        let session = try await auth.getValidSession()
        var body: [String: Any] = ["page": 1, "limit": 60]
        if statusFilter != "all" { body["status"] = statusFilter }
        if !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            body["search"] = search.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/admin/orders-list",
            jsonBody: body,
            headers: auth.vercelHeaders(session: session)
        )
        if res.isSuccessful,
           let data = res.body.data(using: .utf8),
           let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
           let ordersArr = dict["orders"],
           let ordersData = try? JSONSerialization.data(withJSONObject: ordersArr),
           let ordersStr = String(data: ordersData, encoding: .utf8) {
            return auth.client.parseList(OrderRecord.self, from: ordersStr)
        }

        let rawSelect = "id,user_id,service_id,promotion_package_id,link,quantity,total_cost,status,start_count,remains,refund_status,created_at,services(id,name,platform),profiles(id,name,email,phone_number)"
        let select = rawSelect.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawSelect
        let statusParam = statusFilter != "all" ? "&status=eq.\(statusFilter)" : ""
        let fallback = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/orders?select=\(select)\(statusParam)&order=created_at.desc&limit=60",
            headers: auth.supabaseHeaders(session: session)
        )
        if !fallback.isSuccessful {
            throw ApiError(statusCode: fallback.code, message: auth.client.extractErrorMessage(fallback, fallback: "Failed to load admin orders"))
        }
        return auth.client.parseList(OrderRecord.self, from: fallback.body)
    }

    public func adminRetryOrder(orderId: String) async throws -> String {
        let session = try await auth.getValidSession()
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/admin/retry-order",
            jsonBody: ["order_id": orderId],
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Retry failed"))
        }
        return "Order retry submitted to provider."
    }

    public func fetchPendingDeposits() async throws -> [TransactionRecord] {
        let session = try await auth.getValidSession()
        let rawSelect = "id,user_id,type,amount,status,deposit_method,paystack_reference,korapay_reference,moolre_reference,manual_reference,client_reference,created_at,profiles(id,name,email,phone_number)"
        let select = rawSelect.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? rawSelect
        let res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/transactions?type=eq.deposit&status=eq.pending&select=\(select)&order=created_at.desc&limit=50",
            headers: auth.supabaseHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load pending deposits"))
        }
        return auth.client.parseList(TransactionRecord.self, from: res.body)
    }

    public func approveDeposit(_ tx: TransactionRecord) async throws -> String {
        let session = try await auth.getValidSession()
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/approve-deposit-universal",
            jsonBody: [
                "transaction_id": tx.id,
                "payment_method": tx.depositMethod ?? "manual",
                "payment_status": "success",
                "payment_reference": tx.referenceCode
            ],
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Approval failed"))
        }
        return "Deposit approved and wallet credited."
    }

    public func rejectDeposit(transactionId: String) async throws -> String {
        let session = try await auth.getValidSession()
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/reject-transaction",
            jsonBody: ["transaction_id": transactionId],
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Rejection failed"))
        }
        return "Pending deposit rejected."
    }

    public func fetchAdminServices() async throws -> [SmmService] {
        let session = try await auth.getValidSession()
        let select = "id,api_service_id,name,description,platform,rate,rate_unit,min_quantity,max_quantity,service_type,enabled,display_order"
        let res = try await auth.client.get(
            url: "\(session.supabaseUrl)/rest/v1/services?select=\(select)&order=display_order.asc.nullslast,created_at.desc&limit=200",
            headers: auth.supabaseHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load admin services"))
        }
        return auth.client.parseList(SmmService.self, from: res.body)
    }

    public func updateService(
        serviceId: String,
        enabled: Bool,
        rate: Double,
        minQty: Int,
        maxQty: Int
    ) async throws -> String {
        let session = try await auth.getValidSession()
        let encodedId = serviceId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? serviceId
        let res = try await auth.client.patchJson(
            url: "\(session.supabaseUrl)/rest/v1/services?id=eq.\(encodedId)",
            jsonBody: [
                "enabled": enabled,
                "rate": rate,
                "min_quantity": minQty,
                "max_quantity": maxQty
            ],
            headers: auth.supabaseHeaders(session: session, prefer: "return=minimal")
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Service update failed"))
        }
        return "Service updated."
    }

    public func fetchAdminUsers(query: String = "") async throws -> [UserProfile] {
        let session = try await auth.getValidSession()
        let select = "id,email,name,balance,role,phone_number,created_at"
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let url: String
        if !trimmed.isEmpty {
            let encoded = "%\(trimmed)%".addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? trimmed
            url = "\(session.supabaseUrl)/rest/v1/profiles?select=\(select)&or=(name.ilike.\(encoded),email.ilike.\(encoded),phone_number.ilike.\(encoded))&order=created_at.desc&limit=60"
        } else {
            url = "\(session.supabaseUrl)/rest/v1/profiles?select=\(select)&order=created_at.desc&limit=60"
        }
        let res = try await auth.client.get(url: url, headers: auth.supabaseHeaders(session: session))
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Failed to load users"))
        }
        return auth.client.parseList(UserProfile.self, from: res.body)
    }

    public func updateUserBalance(
        userId: String,
        action: String,
        amount: Double,
        reason: String
    ) async throws -> String {
        guard amount > 0.0 else {
            throw ApiError(statusCode: 400, message: "Amount must be greater than zero.")
        }
        let session = try await auth.getValidSession()
        let trimmedReason = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        let res = try await auth.client.postJson(
            url: "\(session.baseUrl)/api/admin/update-user-balance",
            jsonBody: [
                "userId": userId,
                "action": action,
                "amount": amount,
                "reason": trimmedReason.isEmpty ? "Admin mobile adjustment" : trimmedReason
            ],
            headers: auth.vercelHeaders(session: session)
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: auth.client.extractErrorMessage(res, fallback: "Balance adjustment failed"))
        }
        return "User balance updated."
    }
}
