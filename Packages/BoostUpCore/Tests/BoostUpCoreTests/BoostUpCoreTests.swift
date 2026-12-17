import Foundation
import XCTest
@testable import BoostUpCore

final class BoostUpCoreTests: XCTestCase {
    func testServerBaseUrlValidation() {
        XCTAssertEqual(SecurityValidators.validateServerBaseUrl("https://boostupgh.com/"), "https://boostupgh.com")
        XCTAssertEqual(SecurityValidators.validateServerBaseUrl("boostupgh.com"), "https://boostupgh.com")
        XCTAssertEqual(SecurityValidators.validateServerBaseUrl("http://localhost:3000/"), "http://localhost:3000")
        XCTAssertEqual(SecurityValidators.validateServerBaseUrl("http://127.0.0.1:8080"), "http://127.0.0.1:8080")
        XCTAssertNil(SecurityValidators.validateServerBaseUrl("http://example.com"))
        XCTAssertNil(SecurityValidators.validateServerBaseUrl("javascript:alert(1)"))
        XCTAssertNil(SecurityValidators.validateServerBaseUrl(""))
    }

    func testCheckoutUrlValidation() {
        XCTAssertEqual(SecurityValidators.validateCheckoutUrl("https://checkout.paystack.com/abc"), "https://checkout.paystack.com/abc")
        XCTAssertNil(SecurityValidators.validateCheckoutUrl("http://checkout.paystack.com/abc"))
        XCTAssertNil(SecurityValidators.validateCheckoutUrl("javascript:alert(1)"))
        XCTAssertNil(SecurityValidators.validateCheckoutUrl("file:///etc/passwd"))
        XCTAssertNil(SecurityValidators.validateCheckoutUrl(nil))
    }

    func testOrderLinkSanitization() {
        let corrupted = SecurityValidators.sanitizeOrderLink("https://(null)/video/12345")
        XCTAssertNil(corrupted.link)
        XCTAssertTrue(corrupted.error?.contains("Corrupted TikTok link") == true)

        let extracted = SecurityValidators.sanitizeOrderLink("Check this out! https://vm.tiktok.com/ZM12345/ cool")
        XCTAssertEqual(extracted.link, "https://vm.tiktok.com/ZM12345/")
        XCTAssertNil(extracted.error)

        let username = SecurityValidators.sanitizeOrderLink("@boostupgh")
        XCTAssertEqual(username.link, "@boostupgh")
        XCTAssertNil(username.error)
    }

    func testGhanaPhoneNormalization() {
        XCTAssertEqual(SecurityValidators.normalizeGhanaPhone("+233 50 123 4567"), "0501234567")
        XCTAssertEqual(SecurityValidators.normalizeGhanaPhone("233241234567"), "0241234567")
        XCTAssertEqual(SecurityValidators.normalizeGhanaPhone("501234567"), "0501234567")
        XCTAssertEqual(SecurityValidators.normalizeGhanaPhone("0501234567"), "0501234567")
    }

    func testMassOrderParsing() {
        let services = [
            SmmService(id: "svc-tt-1", apiServiceId: "101", name: "TikTok Views", platform: "TikTok", rate: 2.5, rateUnit: 1000, minQuantity: 100, maxQuantity: 50_000)
        ]
        let input = """
        101 | https://vm.tiktok.com/abc | 2000
        101 | https://vm.tiktok.com/abc | 50
        999 | https://vm.tiktok.com/abc | 500
        bad line
        """
        let parsed = SecurityValidators.parseMassOrders(input: input, services: services)
        XCTAssertEqual(parsed.count, 4)
        XCTAssertNil(parsed[0].error)
        XCTAssertEqual(parsed[0].estimatedCost, 5.0, accuracy: 0.001)
        XCTAssertTrue(parsed[1].error?.contains("Minimum quantity") == true)
        XCTAssertTrue(parsed[2].error?.contains("not found") == true)
        XCTAssertTrue(parsed[3].error?.contains("Use format") == true)
    }

    func testServiceCostAndDecoding() throws {
        let json = """
        {
          "id": "svc_1",
          "name": "Instagram Custom Comments",
          "platform": "Instagram",
          "rate": 15.0,
          "rate_unit": 1000,
          "min_quantity": 10,
          "max_quantity": 5000,
          "enabled": true
        }
        """
        let svc = try JSONDecoder().decode(SmmService.self, from: Data(json.utf8))
        XCTAssertTrue(svc.requiresComments)
        XCTAssertEqual(svc.calculateCost(quantity: 200, runs: 2), 6.0, accuracy: 0.001)
        XCTAssertEqual(SecurityValidators.formatRate(svc), "GH₵ 15.00 / 1K")
    }

    func testSessionStoreLifecycle() async {
        let store = SessionStore(persistence: InMemorySessionPersistence())
        await store.saveSupabaseConfig(url: "https://abc.supabase.co", anonKey: "anon-key")
        await store.saveAuthTokens(accessToken: "jwt", refreshToken: "ref", expiresAtEpochSec: 9999999999, userId: "u1")

        var current = await store.current()
        XCTAssertTrue(current.isSignedIn)
        XCTAssertTrue(current.hasSupabaseConfig)

        await store.saveBaseUrl("https://staging.boostupgh.com/")
        current = await store.current()
        XCTAssertEqual(current.baseUrl, "https://staging.boostupgh.com")
        XCTAssertFalse(current.hasSupabaseConfig)

        await store.clearAuthTokens()
        current = await store.current()
        XCTAssertFalse(current.isSignedIn)
    }

    @MainActor
    func testViewModelBootstrapSuccess() async {
        let transport = MockHTTPTransport { _, url in
            if url.path == "/api/config" {
                return HttpCallResult(
                    code: 200,
                    body: #"{"supabase":{"url":"https://demo.supabase.co","anonKey":"anon_123"}}"#,
                    isSuccessful: true
                )
            }
            return HttpCallResult(code: 404, body: "{}", isSuccessful: false)
        }
        let store = SessionStore(persistence: InMemorySessionPersistence())
        let vm = BoostUpViewModel(sessionStore: store, client: BoostUpNetworkClient(transport: transport))

        await vm.bootstrap()
        XCTAssertFalse(vm.isBootstrapping)
        XCTAssertNil(vm.bootstrapError)
        XCTAssertEqual(vm.session.supabaseUrl, "https://demo.supabase.co")
        XCTAssertFalse(vm.isSignedIn)
    }
}

final class MockHTTPTransport: HTTPTransport, @unchecked Sendable {
    private let handler: (String, URL) -> HttpCallResult

    init(handler: @escaping (String, URL) -> HttpCallResult) {
        self.handler = handler
    }

    func send(method: String, url: URL, body: Data?, headers: [String: String]) async throws -> HttpCallResult {
        handler(method, url)
    }
}
