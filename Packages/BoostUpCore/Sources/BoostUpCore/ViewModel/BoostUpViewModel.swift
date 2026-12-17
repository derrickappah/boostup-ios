import Foundation
import Observation

@Observable
@MainActor
public final class BoostUpViewModel {
    // MARK: - Repositories
    public let sessionStore: SessionStore
    public let authRepo: BoostUpAuthRepository
    public let orderWalletRepo: BoostUpOrderWalletRepository
    public let supportAdminRepo: BoostUpSupportAdminRepository

    // MARK: - Session & Bootstrap State
    public var session: StoredSession = StoredSession()
    public var isBootstrapping: Bool = true
    public var bootstrapError: String?

    // MARK: - Auth & Profile State
    public var isAuthBusy: Bool = false
    public var profile: UserProfile?

    // MARK: - Catalog & Orders State
    public var services: [SmmService] = []
    public var promoPackages: [PromoPackage] = []
    public var isLoadingCatalog: Bool = false
    public var isSubmittingOrder: Bool = false
    public var massOrderResults: [MassOrderExecutionResult] = []

    public var orders: [OrderRecord] = []
    public var isLoadingOrders: Bool = false
    public var isSyncingOrders: Bool = false

    // MARK: - Wallet State
    public var paymentConfig: PaymentConfig = PaymentConfig()
    public var transactions: [TransactionRecord] = []
    public var isLoadingWallet: Bool = false
    public var isStartingCheckout: Bool = false
    public var activeCheckout: CheckoutLaunchResult?

    // MARK: - Support State
    public var faqs: [FaqItem] = []
    public var conversation: SupportConversation?
    public var messages: [SupportMessage] = []
    public var tickets: [SupportTicket] = []
    public var isLoadingSupport: Bool = false
    public var isSendingMessage: Bool = false

    // MARK: - Admin State
    public var adminStats: AdminDashboardStats = AdminDashboardStats()
    public var adminDaysFilter: Int? = 30
    public var adminOrders: [OrderRecord] = []
    public var adminPendingDeposits: [TransactionRecord] = []
    public var adminServices: [SmmService] = []
    public var adminUsers: [UserProfile] = []
    public var isLoadingAdmin: Bool = false

    // MARK: - Toast / Feedback
    public var toastMessage: String?

    public var isSignedIn: Bool { session.isSignedIn }
    public var isAdmin: Bool { profile?.isAdmin ?? false }
    public var isSeller: Bool { profile?.isSeller ?? false }

    public init(
        sessionStore: SessionStore = SessionStore(),
        client: BoostUpNetworkClient = BoostUpNetworkClient()
    ) {
        self.sessionStore = sessionStore
        self.authRepo = BoostUpAuthRepository(sessionStore: sessionStore, client: client)
        self.orderWalletRepo = BoostUpOrderWalletRepository(auth: authRepo)
        self.supportAdminRepo = BoostUpSupportAdminRepository(auth: authRepo)
    }

    public func showToast(_ message: String) {
        toastMessage = message
    }

    public func dismissToast() {
        toastMessage = nil
    }

    // MARK: - Bootstrap & Lifecycle

    public func bootstrap() async {
        isBootstrapping = true
        bootstrapError = nil
        session = await sessionStore.current()

        do {
            session = try await authRepo.ensureConfig()
            if session.isSignedIn {
                await hydrateSignedInData()
            }
        } catch {
            bootstrapError = error.localizedDescription
        }
        isBootstrapping = false
    }

    public func onAppResumed() async {
        guard isSignedIn else { return }
        _ = try? await orderWalletRepo.verifyPendingPayments()
        await refreshProfileAndWallet()
    }

    public func updateServerUrl(_ rawUrl: String) async {
        do {
            session = try await authRepo.updateBaseUrl(rawUrl)
            bootstrapError = nil
            showToast("Server URL updated to \(session.baseUrl)")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func cycleThemeMode() async {
        let next = session.themeMode.next()
        await sessionStore.setThemeMode(next)
        session = await sessionStore.current()
    }

    // MARK: - Auth

    public func signInWithPhone(phone: String, password: String) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            profile = try await authRepo.loginWithPhone(rawPhone: phone, password: password)
            session = await sessionStore.current()
            showToast("Welcome back, \(profile?.displayName ?? "Member")!")
            await hydrateSignedInData()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func signInWithEmail(email: String, password: String) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            profile = try await authRepo.loginWithEmail(email: email, password: password)
            session = await sessionStore.current()
            showToast("Welcome back, \(profile?.displayName ?? "Member")!")
            await hydrateSignedInData()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func register(fullName: String, email: String, phone: String, password: String) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            let msg = try await authRepo.registerAccount(fullName: fullName, email: email, rawPhone: phone, password: password)
            session = await sessionStore.current()
            showToast(msg)
            if session.isSignedIn {
                await hydrateSignedInData()
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func prepareGoogleOAuthUrl() async -> URL? {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            return try await authRepo.googleOAuthUrl()
        } catch {
            showToast(error.localizedDescription)
            return nil
        }
    }

    public func handleOAuthCallback(url: URL) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            profile = try await authRepo.completeOAuthCallback(url: url)
            session = await sessionStore.current()
            showToast("Welcome back, \(profile?.displayName ?? "Member")!")
            await hydrateSignedInData()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func signOut() async {
        await authRepo.logout()
        session = await sessionStore.current()
        profile = nil
        services = []
        promoPackages = []
        orders = []
        transactions = []
        messages = []
        tickets = []
        adminOrders = []
        adminPendingDeposits = []
        adminServices = []
        adminUsers = []
        showToast("Signed out.")
    }

    private func hydrateSignedInData() async {
        await refreshProfileAndWallet()
        async let catalogTask: Void = refreshCatalog()
        async let ordersTask: Void = refreshOrders(syncWithProviders: false)
        async let supportTask: Void = refreshSupport()
        _ = await (catalogTask, ordersTask, supportTask)
    }

    // MARK: - Profile & Wallet

    public func refreshProfileAndWallet() async {
        isLoadingWallet = true
        defer { isLoadingWallet = false }
        do {
            profile = try await authRepo.fetchProfile()
            session = await sessionStore.current()
            async let configTask = orderWalletRepo.fetchPaymentConfig()
            async let txTask = orderWalletRepo.fetchTransactions()
            paymentConfig = (try? await configTask) ?? paymentConfig
            transactions = (try? await txTask) ?? transactions
        } catch {
            session = await sessionStore.current()
            showToast(error.localizedDescription)
        }
    }

    public func verifyPendingDepositsNow() async {
        isLoadingWallet = true
        defer { isLoadingWallet = false }
        do {
            try await orderWalletRepo.verifyPendingPayments()
            await refreshProfileAndWallet()
            showToast("Checked pending deposits.")
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func startWebCheckout(gateway: PaymentGatewayOption, amount: Double) async {
        isStartingCheckout = true
        defer { isStartingCheckout = false }
        do {
            let launch = try await orderWalletRepo.initiateWebCheckout(
                gateway: gateway,
                amount: amount,
                email: profile?.email,
                phoneNumber: profile?.phoneNumber
            )
            activeCheckout = launch
            if let msg = launch.message {
                showToast(msg)
            }
        } catch {
            showToast(error.localizedDescription)
        }
    }

    // MARK: - Catalog & Orders

    public func refreshCatalog() async {
        isLoadingCatalog = true
        defer { isLoadingCatalog = false }
        do {
            async let svcTask = orderWalletRepo.fetchServices(isSellerOrAdmin: isSeller)
            async let promoTask = orderWalletRepo.fetchPromoPackages()
            services = try await svcTask
            promoPackages = (try? await promoTask) ?? []
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func placeSingleOrder(
        service: SmmService,
        link: String,
        quantity: Int,
        comments: String?,
        dripFeedEnabled: Bool,
        dripRuns: Int,
        dripIntervalMinutes: Int
    ) async -> Bool {
        isSubmittingOrder = true
        defer { isSubmittingOrder = false }
        do {
            let msg = try await orderWalletRepo.placeSingleOrder(
                service: service,
                rawLink: link,
                quantity: quantity,
                comments: comments,
                dripFeedEnabled: dripFeedEnabled,
                dripRuns: dripRuns,
                dripIntervalMinutes: dripIntervalMinutes
            )
            showToast(msg)
            await refreshProfileAndWallet()
            await refreshOrders(syncWithProviders: false)
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func placePromoOrder(promo: PromoPackage, link: String, quantity: Int) async -> Bool {
        isSubmittingOrder = true
        defer { isSubmittingOrder = false }
        do {
            let msg = try await orderWalletRepo.placePromoPackageOrder(promo: promo, rawLink: link, quantity: quantity)
            showToast(msg)
            await refreshProfileAndWallet()
            await refreshOrders(syncWithProviders: false)
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func submitMassOrders(lines: [MassOrderParsedLine]) async {
        isSubmittingOrder = true
        defer { isSubmittingOrder = false }
        massOrderResults = await orderWalletRepo.submitMassOrders(validLines: lines)
        let succeeded = massOrderResults.filter(\.success).count
        showToast("Mass order complete: \(succeeded)/\(massOrderResults.count) succeeded.")
        await refreshProfileAndWallet()
        await refreshOrders(syncWithProviders: false)
    }

    public func refreshOrders(syncWithProviders: Bool = false) async {
        if syncWithProviders {
            isSyncingOrders = true
        } else {
            isLoadingOrders = true
        }
        defer {
            isLoadingOrders = false
            isSyncingOrders = false
        }
        do {
            if syncWithProviders {
                let activeIds = orders.filter { $0.canCancel }.map(\.id)
                _ = try? await orderWalletRepo.syncOrdersStatus(orderIds: activeIds)
            }
            orders = try await orderWalletRepo.fetchMyOrders()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func cancelOrder(orderId: String) async {
        do {
            let msg = try await orderWalletRepo.cancelOrder(orderId: orderId)
            showToast(msg)
            await refreshOrders(syncWithProviders: false)
            await refreshProfileAndWallet()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func requestOrderRefill(order: OrderRecord) async {
        do {
            _ = try await supportAdminRepo.createSupportTicket(
                category: "refill",
                subcategory: "order_refill",
                orderId: order.id,
                message: "Refill requested for \(order.displayTitle) (\(order.link))."
            )
            showToast("Refill request submitted to support.")
            await refreshSupport()
        } catch {
            showToast(error.localizedDescription)
        }
    }

    // MARK: - Support

    public func refreshSupport() async {
        isLoadingSupport = true
        defer { isLoadingSupport = false }
        do {
            async let faqsTask = supportAdminRepo.fetchFaqs()
            async let ticketsTask = supportAdminRepo.fetchMyTickets()
            faqs = (try? await faqsTask) ?? faqs
            tickets = (try? await ticketsTask) ?? tickets
            let conv = try await supportAdminRepo.getOrCreateConversation()
            conversation = conv
            messages = try await supportAdminRepo.fetchMessages(conversationId: conv.id)
        } catch {
            // Non-fatal during background hydrate
        }
    }

    public func sendChatMessage(_ text: String) async -> Bool {
        isSendingMessage = true
        defer { isSendingMessage = false }
        do {
            let conv: SupportConversation
            if let existing = conversation {
                conv = existing
            } else {
                conv = try await supportAdminRepo.getOrCreateConversation()
                conversation = conv
            }
            let sent = try await supportAdminRepo.sendMessage(conversationId: conv.id, content: text)
            messages.append(sent)
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    public func createTicket(category: String, subcategory: String, orderId: String?, message: String) async -> Bool {
        do {
            let ticket = try await supportAdminRepo.createSupportTicket(
                category: category,
                subcategory: subcategory,
                orderId: orderId,
                message: message
            )
            tickets.insert(ticket, at: 0)
            showToast("Support ticket created.")
            return true
        } catch {
            showToast(error.localizedDescription)
            return false
        }
    }

    // MARK: - Admin

    public func loadAdminData(daysBack: Int? = nil) async {
        guard isAdmin else { return }
        adminDaysFilter = daysBack
        isLoadingAdmin = true
        defer { isLoadingAdmin = false }
        do {
            async let statsTask = supportAdminRepo.fetchAdminStats(daysBack: daysBack)
            async let ordersTask = supportAdminRepo.fetchAdminOrders()
            async let depositsTask = supportAdminRepo.fetchPendingDeposits()
            async let servicesTask = supportAdminRepo.fetchAdminServices()
            async let usersTask = supportAdminRepo.fetchAdminUsers()

            adminStats = (try? await statsTask) ?? adminStats
            adminOrders = (try? await ordersTask) ?? adminOrders
            adminPendingDeposits = (try? await depositsTask) ?? adminPendingDeposits
            adminServices = (try? await servicesTask) ?? adminServices
            adminUsers = (try? await usersTask) ?? adminUsers
        }
    }

    public func adminRetryOrder(orderId: String) async {
        do {
            let msg = try await supportAdminRepo.adminRetryOrder(orderId: orderId)
            showToast(msg)
            await loadAdminData(daysBack: adminDaysFilter)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func adminApproveDeposit(_ tx: TransactionRecord) async {
        do {
            let msg = try await supportAdminRepo.approveDeposit(tx)
            showToast(msg)
            await loadAdminData(daysBack: adminDaysFilter)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func adminRejectDeposit(transactionId: String) async {
        do {
            let msg = try await supportAdminRepo.rejectDeposit(transactionId: transactionId)
            showToast(msg)
            await loadAdminData(daysBack: adminDaysFilter)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func adminUpdateService(serviceId: String, enabled: Bool, rate: Double, minQty: Int, maxQty: Int) async {
        do {
            let msg = try await supportAdminRepo.updateService(serviceId: serviceId, enabled: enabled, rate: rate, minQty: minQty, maxQty: maxQty)
            showToast(msg)
            await loadAdminData(daysBack: adminDaysFilter)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func adminSearchUsers(query: String) async {
        do {
            adminUsers = try await supportAdminRepo.fetchAdminUsers(query: query)
        } catch {
            showToast(error.localizedDescription)
        }
    }

    public func adminAdjustUserBalance(userId: String, action: String, amount: Double, reason: String) async {
        do {
            let msg = try await supportAdminRepo.updateUserBalance(userId: userId, action: action, amount: amount, reason: reason)
            showToast(msg)
            await loadAdminData(daysBack: adminDaysFilter)
        } catch {
            showToast(error.localizedDescription)
        }
    }
}
