import Foundation

public enum ThemeMode: String, Codable, CaseIterable, Sendable {
    case system = "SYSTEM"
    case light = "LIGHT"
    case dark = "DARK"

    public func next() -> ThemeMode {
        switch self {
        case .light: return .dark
        case .dark: return .system
        case .system: return .light
        }
    }

    public var label: String {
        switch self {
        case .system: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }
}

public struct PublicConfigResponse: Codable, Sendable, Equatable {
    public let supabase: SupabasePublicConfig?

    public init(supabase: SupabasePublicConfig? = nil) {
        self.supabase = supabase
    }
}

public struct SupabasePublicConfig: Codable, Sendable, Equatable {
    public let url: String?
    public let anonKey: String?

    public init(url: String? = nil, anonKey: String? = nil) {
        self.url = url
        self.anonKey = anonKey
    }
}

public struct SupabaseAuthUser: Codable, Sendable, Equatable {
    public let id: String
    public let email: String?

    public init(id: String = "", email: String? = nil) {
        self.id = id
        self.email = email
    }
}

public struct SupabaseSessionDto: Codable, Sendable, Equatable {
    public let accessToken: String?
    public let refreshToken: String?
    public let expiresAt: Int64?
    public let expiresIn: Int64?
    public let user: SupabaseAuthUser?

    enum CodingKeys: String, CodingKey {
        case accessToken = "access_token"
        case refreshToken = "refresh_token"
        case expiresAt = "expires_at"
        case expiresIn = "expires_in"
        case user
    }

    public init(
        accessToken: String? = nil,
        refreshToken: String? = nil,
        expiresAt: Int64? = nil,
        expiresIn: Int64? = nil,
        user: SupabaseAuthUser? = nil
    ) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
        self.expiresIn = expiresIn
        self.user = user
    }
}

public struct PhoneLoginResponse: Codable, Sendable, Equatable {
    public let success: Bool?
    public let session: SupabaseSessionDto?
    public let user: SupabaseAuthUser?
    public let error: String?
    public let message: String?

    public init(
        success: Bool? = nil,
        session: SupabaseSessionDto? = nil,
        user: SupabaseAuthUser? = nil,
        error: String? = nil,
        message: String? = nil
    ) {
        self.success = success
        self.session = session
        self.user = user
        self.error = error
        self.message = message
    }
}

public struct UserProfile: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let email: String?
    public let name: String?
    public let balance: Double
    public let role: String
    public let phoneNumber: String?
    public let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, email, name, balance, role
        case phoneNumber = "phone_number"
        case createdAt = "created_at"
    }

    public init(
        id: String = "",
        email: String? = nil,
        name: String? = nil,
        balance: Double = 0.0,
        role: String = "user",
        phoneNumber: String? = nil,
        createdAt: String? = nil
    ) {
        self.id = id
        self.email = email
        self.name = name
        self.balance = balance
        self.role = role
        self.phoneNumber = phoneNumber
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email)
        name = try c.decodeIfPresent(String.self, forKey: .name)
        balance = try c.decodeIfPresent(Double.self, forKey: .balance) ?? 0.0
        role = try c.decodeIfPresent(String.self, forKey: .role) ?? "user"
        phoneNumber = try c.decodeIfPresent(String.self, forKey: .phoneNumber)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt)
    }

    public var isAdmin: Bool {
        let lower = role.lowercased()
        return lower == "admin" || lower == "super_admin"
    }

    public var isSeller: Bool {
        isAdmin || role.lowercased() == "seller"
    }

    public var displayName: String {
        if let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return name
        }
        if let email, let prefix = email.split(separator: "@").first, !prefix.isEmpty {
            return String(prefix)
        }
        if let phoneNumber, !phoneNumber.isEmpty {
            return phoneNumber
        }
        return "Member"
    }
}

public struct SmmService: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let apiServiceId: String?
    public let name: String
    public let description: String?
    public let platform: String
    public let rate: Double
    public let rateUnit: Int?
    public let minQuantity: Int
    public let maxQuantity: Int
    public let serviceType: String?
    public let enabled: Bool
    public let refillEnabled: Bool?
    public let cancelEnabled: Bool?
    public let isCombo: Bool?
    public let sellerOnly: Bool?
    public let displayOrder: Int?

    enum CodingKeys: String, CodingKey {
        case id, name, description, platform, rate, enabled
        case apiServiceId = "api_service_id"
        case rateUnit = "rate_unit"
        case minQuantity = "min_quantity"
        case maxQuantity = "max_quantity"
        case serviceType = "service_type"
        case refillEnabled = "refill_enabled"
        case cancelEnabled = "cancel_enabled"
        case isCombo = "is_combo"
        case sellerOnly = "seller_only"
        case displayOrder = "display_order"
    }

    public init(
        id: String = "",
        apiServiceId: String? = nil,
        name: String = "",
        description: String? = nil,
        platform: String = "Other",
        rate: Double = 0.0,
        rateUnit: Int? = 1000,
        minQuantity: Int = 10,
        maxQuantity: Int = 100_000,
        serviceType: String? = nil,
        enabled: Bool = true,
        refillEnabled: Bool? = false,
        cancelEnabled: Bool? = false,
        isCombo: Bool? = false,
        sellerOnly: Bool? = false,
        displayOrder: Int? = nil
    ) {
        self.id = id
        self.apiServiceId = apiServiceId
        self.name = name
        self.description = description
        self.platform = platform
        self.rate = rate
        self.rateUnit = rateUnit
        self.minQuantity = minQuantity
        self.maxQuantity = maxQuantity
        self.serviceType = serviceType
        self.enabled = enabled
        self.refillEnabled = refillEnabled
        self.cancelEnabled = cancelEnabled
        self.isCombo = isCombo
        self.sellerOnly = sellerOnly
        self.displayOrder = displayOrder
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        apiServiceId = try c.decodeIfPresent(String.self, forKey: .apiServiceId)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        description = try c.decodeIfPresent(String.self, forKey: .description)
        platform = try c.decodeIfPresent(String.self, forKey: .platform) ?? "Other"
        rate = try c.decodeIfPresent(Double.self, forKey: .rate) ?? 0.0
        rateUnit = try c.decodeIfPresent(Int.self, forKey: .rateUnit) ?? 1000
        minQuantity = try c.decodeIfPresent(Int.self, forKey: .minQuantity) ?? 10
        maxQuantity = try c.decodeIfPresent(Int.self, forKey: .maxQuantity) ?? 100_000
        serviceType = try c.decodeIfPresent(String.self, forKey: .serviceType)
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        refillEnabled = try c.decodeIfPresent(Bool.self, forKey: .refillEnabled)
        cancelEnabled = try c.decodeIfPresent(Bool.self, forKey: .cancelEnabled)
        isCombo = try c.decodeIfPresent(Bool.self, forKey: .isCombo)
        sellerOnly = try c.decodeIfPresent(Bool.self, forKey: .sellerOnly)
        displayOrder = try c.decodeIfPresent(Int.self, forKey: .displayOrder)
    }

    public var effectiveRateUnit: Int {
        max(rateUnit ?? 1000, 1)
    }

    public var requiresComments: Bool {
        if let serviceType, serviceType.localizedCaseInsensitiveContains("comment") {
            return true
        }
        return name.localizedCaseInsensitiveContains("custom comment")
    }

    public func calculateCost(quantity: Int, runs: Int = 1) -> Double {
        guard quantity > 0, runs > 0 else { return 0.0 }
        return (Double(quantity) * Double(runs) / Double(effectiveRateUnit)) * rate
    }
}

public struct PromoPackage: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let name: String
    public let description: String?
    public let platform: String?
    public let price: Double
    public let quantity: Int?
    public let minQuantity: Int?
    public let maxQuantity: Int?
    public let enabled: Bool

    enum CodingKeys: String, CodingKey {
        case id, name, description, platform, price, quantity, enabled
        case minQuantity = "min_quantity"
        case maxQuantity = "max_quantity"
    }

    public init(
        id: String = "",
        name: String = "",
        description: String? = nil,
        platform: String? = "Promo",
        price: Double = 0.0,
        quantity: Int? = nil,
        minQuantity: Int? = nil,
        maxQuantity: Int? = nil,
        enabled: Bool = true
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.platform = platform
        self.price = price
        self.quantity = quantity
        self.minQuantity = minQuantity
        self.maxQuantity = maxQuantity
        self.enabled = enabled
    }
}

public struct OrderServiceRef: Codable, Sendable, Equatable {
    public let id: String?
    public let name: String?
    public let platform: String?
    public let refillEnabled: Bool?
    public let cancelEnabled: Bool?

    enum CodingKeys: String, CodingKey {
        case id, name, platform
        case refillEnabled = "refill_enabled"
        case cancelEnabled = "cancel_enabled"
    }

    public init(id: String? = nil, name: String? = nil, platform: String? = nil, refillEnabled: Bool? = nil, cancelEnabled: Bool? = nil) {
        self.id = id
        self.name = name
        self.platform = platform
        self.refillEnabled = refillEnabled
        self.cancelEnabled = cancelEnabled
    }
}

public struct OrderPackageRef: Codable, Sendable, Equatable {
    public let id: String?
    public let name: String?
    public let platform: String?

    public init(id: String? = nil, name: String? = nil, platform: String? = nil) {
        self.id = id
        self.name = name
        self.platform = platform
    }
}

public struct OrderUserRef: Codable, Sendable, Equatable {
    public let id: String?
    public let name: String?
    public let email: String?
    public let phoneNumber: String?

    enum CodingKeys: String, CodingKey {
        case id, name, email
        case phoneNumber = "phone_number"
    }

    public init(id: String? = nil, name: String? = nil, email: String? = nil, phoneNumber: String? = nil) {
        self.id = id
        self.name = name
        self.email = email
        self.phoneNumber = phoneNumber
    }
}

public struct OrderRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let userId: String?
    public let serviceId: String?
    public let promotionPackageId: String?
    public let link: String
    public let quantity: Int
    public let totalCost: Double
    public let status: String
    public let startCount: Int?
    public let remains: Int?
    public let refundStatus: String?
    public let createdAt: String?
    public let services: OrderServiceRef?
    public let promotionPackages: OrderPackageRef?
    public let profiles: OrderUserRef?

    enum CodingKeys: String, CodingKey {
        case id, link, quantity, status, remains, services, profiles
        case userId = "user_id"
        case serviceId = "service_id"
        case promotionPackageId = "promotion_package_id"
        case totalCost = "total_cost"
        case startCount = "start_count"
        case refundStatus = "refund_status"
        case createdAt = "created_at"
        case promotionPackages = "promotion_packages"
    }

    public init(
        id: String = "",
        userId: String? = nil,
        serviceId: String? = nil,
        promotionPackageId: String? = nil,
        link: String = "",
        quantity: Int = 0,
        totalCost: Double = 0.0,
        status: String = "pending",
        startCount: Int? = nil,
        remains: Int? = nil,
        refundStatus: String? = nil,
        createdAt: String? = nil,
        services: OrderServiceRef? = nil,
        promotionPackages: OrderPackageRef? = nil,
        profiles: OrderUserRef? = nil
    ) {
        self.id = id
        self.userId = userId
        self.serviceId = serviceId
        self.promotionPackageId = promotionPackageId
        self.link = link
        self.quantity = quantity
        self.totalCost = totalCost
        self.status = status
        self.startCount = startCount
        self.remains = remains
        self.refundStatus = refundStatus
        self.createdAt = createdAt
        self.services = services
        self.promotionPackages = promotionPackages
        self.profiles = profiles
    }

    public var displayTitle: String {
        services?.name ?? promotionPackages?.name ?? "Order #\(id.prefix(8))"
    }

    public var displayPlatform: String {
        services?.platform ?? promotionPackages?.platform ?? "SMM"
    }

    public var canCancel: Bool {
        let normalized = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["pending", "processing", "in progress"].contains(normalized)
    }

    public var canRefill: Bool {
        if services?.refillEnabled == true { return true }
        let normalized = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["completed", "partial"].contains(normalized)
    }
}

public struct TransactionRecord: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let userId: String?
    public let type: String
    public let amount: Double
    public let status: String
    public let depositMethod: String?
    public let paystackReference: String?
    public let korapayReference: String?
    public let moolreReference: String?
    public let manualReference: String?
    public let clientReference: String?
    public let description: String?
    public let createdAt: String?
    public let profiles: OrderUserRef?

    enum CodingKeys: String, CodingKey {
        case id, type, amount, status, description, profiles
        case userId = "user_id"
        case depositMethod = "deposit_method"
        case paystackReference = "paystack_reference"
        case korapayReference = "korapay_reference"
        case moolreReference = "moolre_reference"
        case manualReference = "manual_reference"
        case clientReference = "client_reference"
        case createdAt = "created_at"
    }

    public init(
        id: String = "",
        userId: String? = nil,
        type: String = "deposit",
        amount: Double = 0.0,
        status: String = "pending",
        depositMethod: String? = nil,
        paystackReference: String? = nil,
        korapayReference: String? = nil,
        moolreReference: String? = nil,
        manualReference: String? = nil,
        clientReference: String? = nil,
        description: String? = nil,
        createdAt: String? = nil,
        profiles: OrderUserRef? = nil
    ) {
        self.id = id
        self.userId = userId
        self.type = type
        self.amount = amount
        self.status = status
        self.depositMethod = depositMethod
        self.paystackReference = paystackReference
        self.korapayReference = korapayReference
        self.moolreReference = moolreReference
        self.manualReference = manualReference
        self.clientReference = clientReference
        self.description = description
        self.createdAt = createdAt
        self.profiles = profiles
    }

    public var referenceCode: String {
        let candidates = [clientReference, moolreReference, korapayReference, paystackReference, manualReference]
        for candidate in candidates {
            if let value = candidate, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return value
            }
        }
        return String(id.prefix(10))
    }

    public var isCredit: Bool {
        ["deposit", "refund", "credit", "bonus", "referral"].contains(type.lowercased())
    }
}

public struct AppSettingRow: Codable, Sendable, Equatable {
    public let key: String
    public let value: String?

    public init(key: String = "", value: String? = nil) {
        self.key = key
        self.value = value
    }
}

public struct PaymentGatewayOption: Sendable, Identifiable, Equatable {
    public let id: String
    public let label: String
    public let subtitle: String
    public let minDeposit: Double
    public let maxDeposit: Double
    public let currency: String
    public let convenienceFeeNote: String?

    public init(
        id: String,
        label: String,
        subtitle: String,
        minDeposit: Double,
        maxDeposit: Double,
        currency: String = "GHS",
        convenienceFeeNote: String? = nil
    ) {
        self.id = id
        self.label = label
        self.subtitle = subtitle
        self.minDeposit = minDeposit
        self.maxDeposit = maxDeposit
        self.currency = currency
        self.convenienceFeeNote = convenienceFeeNote
    }
}

public struct PaymentConfig: Sendable, Equatable {
    public let gateways: [PaymentGatewayOption]
    public let whatsappNumber: String
    public let supportPhone: String

    public init(
        gateways: [PaymentGatewayOption] = [],
        whatsappNumber: String = "0500861771",
        supportPhone: String = "0500861771"
    ) {
        self.gateways = gateways
        self.whatsappNumber = whatsappNumber
        self.supportPhone = supportPhone
    }
}

public struct CheckoutLaunchResult: Sendable, Equatable, Identifiable {
    public let id = UUID()
    public let checkoutUrl: String
    public let reference: String?
    public let message: String?

    public init(checkoutUrl: String, reference: String? = nil, message: String? = nil) {
        self.checkoutUrl = checkoutUrl
        self.reference = reference
        self.message = message
    }
}

public struct FaqItem: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let question: String
    public let answer: String
    public let order: Int?

    public init(id: String = "", question: String = "", answer: String = "", order: Int? = 0) {
        self.id = id
        self.question = question
        self.answer = answer
        self.order = order
    }
}

public struct SupportConversation: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let userId: String
    public let status: String
    public let subject: String?
    public let priority: String?
    public let createdAt: String?
    public let lastMessageAt: String?

    enum CodingKeys: String, CodingKey {
        case id, status, subject, priority
        case userId = "user_id"
        case createdAt = "created_at"
        case lastMessageAt = "last_message_at"
    }

    public init(
        id: String = "",
        userId: String = "",
        status: String = "open",
        subject: String? = nil,
        priority: String? = "normal",
        createdAt: String? = nil,
        lastMessageAt: String? = nil
    ) {
        self.id = id
        self.userId = userId
        self.status = status
        self.subject = subject
        self.priority = priority
        self.createdAt = createdAt
        self.lastMessageAt = lastMessageAt
    }
}

public struct SupportTicket: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let userId: String
    public let category: String
    public let subcategory: String?
    public let orderId: String?
    public let status: String
    public let createdAt: String?
    public let updatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id, category, subcategory, status
        case userId = "user_id"
        case orderId = "order_id"
        case createdAt = "created_at"
        case updatedAt = "updated_at"
    }

    public init(
        id: String = "",
        userId: String = "",
        category: String = "general",
        subcategory: String? = nil,
        orderId: String? = nil,
        status: String = "open",
        createdAt: String? = nil,
        updatedAt: String? = nil
    ) {
        self.id = id
        self.userId = userId
        self.category = category
        self.subcategory = subcategory
        self.orderId = orderId
        self.status = status
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct SupportMessage: Codable, Sendable, Identifiable, Equatable {
    public let id: String
    public let conversationId: String?
    public let ticketId: String?
    public let senderId: String?
    public let senderRole: String
    public let content: String
    public let createdAt: String?

    enum CodingKeys: String, CodingKey {
        case id, content
        case conversationId = "conversation_id"
        case ticketId = "ticket_id"
        case senderId = "sender_id"
        case senderRole = "sender_role"
        case createdAt = "created_at"
    }

    public init(
        id: String = "",
        conversationId: String? = nil,
        ticketId: String? = nil,
        senderId: String? = nil,
        senderRole: String = "user",
        content: String = "",
        createdAt: String? = nil
    ) {
        self.id = id
        self.conversationId = conversationId
        self.ticketId = ticketId
        self.senderId = senderId
        self.senderRole = senderRole
        self.content = content
        self.createdAt = createdAt
    }
}

public struct AdminDashboardStats: Sendable, Equatable {
    public let totalRevenue: Double
    public let totalDeposits: Double
    public let totalOrders: Int
    public let pendingOrders: Int
    public let completedOrders: Int
    public let totalUsers: Int
    public let activeUsers: Int
    public let openTickets: Int

    public init(
        totalRevenue: Double = 0.0,
        totalDeposits: Double = 0.0,
        totalOrders: Int = 0,
        pendingOrders: Int = 0,
        completedOrders: Int = 0,
        totalUsers: Int = 0,
        activeUsers: Int = 0,
        openTickets: Int = 0
    ) {
        self.totalRevenue = totalRevenue
        self.totalDeposits = totalDeposits
        self.totalOrders = totalOrders
        self.pendingOrders = pendingOrders
        self.completedOrders = completedOrders
        self.totalUsers = totalUsers
        self.activeUsers = activeUsers
        self.openTickets = openTickets
    }
}

public struct MassOrderParsedLine: Sendable, Identifiable, Equatable {
    public var id: Int { lineNumber }
    public let lineNumber: Int
    public let raw: String
    public let serviceIdQuery: String
    public let matchedService: SmmService?
    public let link: String
    public let quantity: Int
    public let estimatedCost: Double
    public let error: String?

    public init(
        lineNumber: Int,
        raw: String,
        serviceIdQuery: String,
        matchedService: SmmService?,
        link: String,
        quantity: Int,
        estimatedCost: Double,
        error: String?
    ) {
        self.lineNumber = lineNumber
        self.raw = raw
        self.serviceIdQuery = serviceIdQuery
        self.matchedService = matchedService
        self.link = link
        self.quantity = quantity
        self.estimatedCost = estimatedCost
        self.error = error
    }
}

public struct MassOrderExecutionResult: Sendable, Identifiable, Equatable {
    public var id: Int { lineNumber }
    public let lineNumber: Int
    public let serviceName: String
    public let success: Bool
    public let message: String

    public init(lineNumber: Int, serviceName: String, success: Bool, message: String) {
        self.lineNumber = lineNumber
        self.serviceName = serviceName
        self.success = success
        self.message = message
    }
}
