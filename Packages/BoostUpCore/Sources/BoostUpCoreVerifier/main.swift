import Foundation
import BoostUpCore

final class MockTransport: HTTPTransport, @unchecked Sendable {
    private let handler: (String, URL) -> HttpCallResult
    init(handler: @escaping (String, URL) -> HttpCallResult) { self.handler = handler }
    func send(method: String, url: URL, body: Data?, headers: [String: String]) async throws -> HttpCallResult {
        handler(method, url)
    }
}

@main
struct BoostUpCoreVerifier {
    static func assertTrue(_ cond: Bool, _ msg: String) {
        if !cond {
            fputs("FAIL: \(msg)\n", stderr)
            exit(1)
        }
    }

    static func main() async throws {
        // 1. Server URL validation
        assertTrue(SecurityValidators.validateServerBaseUrl("https://boostupgh.com/") == "https://boostupgh.com", "https base url")
        assertTrue(SecurityValidators.validateServerBaseUrl("boostupgh.com") == "https://boostupgh.com", "bare domain")
        assertTrue(SecurityValidators.validateServerBaseUrl("http://localhost:3000/") == "http://localhost:3000", "localhost http")
        assertTrue(SecurityValidators.validateServerBaseUrl("http://example.com") == nil, "block public http")
        assertTrue(SecurityValidators.validateServerBaseUrl("javascript:alert(1)") == nil, "block javascript scheme")
        print("PASS: Server URL validation")

        // 2. Checkout URL validation
        assertTrue(SecurityValidators.validateCheckoutUrl("https://checkout.paystack.com/abc") == "https://checkout.paystack.com/abc", "valid https checkout")
        assertTrue(SecurityValidators.validateCheckoutUrl("http://checkout.paystack.com/abc") == nil, "block http checkout")
        assertTrue(SecurityValidators.validateCheckoutUrl("javascript:alert(1)") == nil, "block js checkout")
        print("PASS: Checkout URL validation")

        // 3. Order link sanitization
        let corrupted = SecurityValidators.sanitizeOrderLink("https://(null)/video/12345")
        assertTrue(corrupted.link == nil && (corrupted.error?.contains("Corrupted TikTok link") == true), "tiktok null detection")
        let extracted = SecurityValidators.sanitizeOrderLink("Check this! https://vm.tiktok.com/ZM12345/ wow")
        assertTrue(extracted.link == "https://vm.tiktok.com/ZM12345/" && extracted.error == nil, "url extraction")
        let handle = SecurityValidators.sanitizeOrderLink("@boostupgh")
        assertTrue(handle.link == "@boostupgh" && handle.error == nil, "handle allowed")
        print("PASS: Order link sanitization")

        // 4. Ghana phone normalization
        assertTrue(SecurityValidators.normalizeGhanaPhone("+233 50 123 4567") == "0501234567", "+233 format")
        assertTrue(SecurityValidators.normalizeGhanaPhone("233241234567") == "0241234567", "233 format")
        assertTrue(SecurityValidators.normalizeGhanaPhone("501234567") == "0501234567", "9-digit format")
        print("PASS: Ghana phone normalization")

        // 5. Mass order parsing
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
        assertTrue(parsed.count == 4, "4 parsed lines")
        assertTrue(parsed[0].error == nil && abs(parsed[0].estimatedCost - 5.0) < 0.001, "valid line cost")
        assertTrue(parsed[1].error?.contains("Minimum quantity") == true, "min quantity check")
        assertTrue(parsed[2].error?.contains("not found") == true, "missing service check")
        assertTrue(parsed[3].error?.contains("Use format") == true, "bad format check")
        print("PASS: Mass order parsing")

        // 6. Models & cost calculation
        let json = #"{"id":"svc_1","name":"Instagram Custom Comments","platform":"Instagram","rate":15.0,"rate_unit":1000,"min_quantity":10,"max_quantity":5000,"enabled":true}"#
        let svc = try JSONDecoder().decode(SmmService.self, from: Data(json.utf8))
        assertTrue(svc.requiresComments, "requiresComments")
        assertTrue(abs(svc.calculateCost(quantity: 200, runs: 2) - 6.0) < 0.001, "calculateCost")
        assertTrue(SecurityValidators.formatRate(svc) == "₵15.00 / 1K", "formatRate")
        print("PASS: Models & cost calculation")

        // 7. SessionStore lifecycle
        let store = SessionStore(persistence: InMemorySessionPersistence())
        await store.saveSupabaseConfig(url: "https://abc.supabase.co", anonKey: "anon-key")
        await store.saveAuthTokens(accessToken: "jwt", refreshToken: "ref", expiresAtEpochSec: 9999999999, userId: "u1")
        var current = await store.current()
        assertTrue(current.isSignedIn && current.hasSupabaseConfig, "signed in")
        await store.saveBaseUrl("https://staging.boostupgh.com/")
        current = await store.current()
        assertTrue(current.baseUrl == "https://staging.boostupgh.com" && !current.hasSupabaseConfig, "cleared config on baseUrl change")
        await store.clearAuthTokens()
        current = await store.current()
        assertTrue(!current.isSignedIn, "signed out")
        print("PASS: SessionStore lifecycle")

        // 8. BoostUpViewModel bootstrap
        let transport = MockTransport { _, url in
            if url.path == "/api/config" {
                return HttpCallResult(code: 200, body: #"{"supabase":{"url":"https://demo.supabase.co","anonKey":"anon_123"}}"#, isSuccessful: true)
            }
            return HttpCallResult(code: 404, body: "{}", isSuccessful: false)
        }
        let vm = await MainActor.run {
            BoostUpViewModel(sessionStore: SessionStore(persistence: InMemorySessionPersistence()), client: BoostUpNetworkClient(transport: transport))
        }
        await vm.bootstrap()
        let ok = await MainActor.run {
            !vm.isBootstrapping && vm.bootstrapError == nil && vm.session.supabaseUrl == "https://demo.supabase.co"
        }
        assertTrue(ok, "ViewModel bootstrap")
        print("PASS: BoostUpViewModel bootstrap")

        print("ALL 8 BOOSTUPCORE VERIFICATION SUITES PASSED!")
    }
}
