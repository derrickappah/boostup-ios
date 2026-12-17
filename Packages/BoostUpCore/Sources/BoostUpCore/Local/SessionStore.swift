import Foundation

public struct StoredSession: Codable, Sendable, Equatable {
    public static let defaultBaseUrl = "https://boostupgh.com"

    public let baseUrl: String
    public let supabaseUrl: String
    public let supabaseAnonKey: String
    public let accessToken: String
    public let refreshToken: String
    public let expiresAtEpochSec: Int64
    public let userId: String
    public let themeMode: ThemeMode

    public init(
        baseUrl: String = StoredSession.defaultBaseUrl,
        supabaseUrl: String = "",
        supabaseAnonKey: String = "",
        accessToken: String = "",
        refreshToken: String = "",
        expiresAtEpochSec: Int64 = 0,
        userId: String = "",
        themeMode: ThemeMode = .light
    ) {
        self.baseUrl = baseUrl
        self.supabaseUrl = supabaseUrl
        self.supabaseAnonKey = supabaseAnonKey
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAtEpochSec = expiresAtEpochSec
        self.userId = userId
        self.themeMode = themeMode
    }

    public var isSignedIn: Bool {
        !accessToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !userId.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public var hasSupabaseConfig: Bool {
        !supabaseUrl.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !supabaseAnonKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

public protocol SessionPersistence: Sendable {
    func load() -> StoredSession
    func save(_ session: StoredSession)
}

public final class UserDefaultsSessionPersistence: SessionPersistence, @unchecked Sendable {
    private let defaults: UserDefaults
    private let key: String

    public init(suiteName: String? = nil, key: String = "boostup_gh_session_v1") {
        if let suiteName, let suite = UserDefaults(suiteName: suiteName) {
            self.defaults = suite
        } else {
            self.defaults = .standard
        }
        self.key = key
    }

    public func load() -> StoredSession {
        guard let data = defaults.data(forKey: key),
              let decoded = try? JSONDecoder().decode(StoredSession.self, from: data) else {
            return StoredSession()
        }
        return decoded
    }

    public func save(_ session: StoredSession) {
        if let data = try? JSONEncoder().encode(session) {
            defaults.set(data, forKey: key)
        }
    }
}

public final class InMemorySessionPersistence: SessionPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: StoredSession

    public init(initial: StoredSession = StoredSession()) {
        self.stored = initial
    }

    public func load() -> StoredSession {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }

    public func save(_ session: StoredSession) {
        lock.lock()
        defer { lock.unlock() }
        stored = session
    }
}

public actor SessionStore {
    private let persistence: SessionPersistence
    private var cached: StoredSession

    public init(persistence: SessionPersistence = UserDefaultsSessionPersistence()) {
        self.persistence = persistence
        self.cached = persistence.load()
    }

    public func current() -> StoredSession {
        cached
    }

    public func saveBaseUrl(_ url: String) {
        let cleaned = url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        cached = StoredSession(
            baseUrl: cleaned.isEmpty ? StoredSession.defaultBaseUrl : cleaned,
            supabaseUrl: "",
            supabaseAnonKey: "",
            accessToken: cached.accessToken,
            refreshToken: cached.refreshToken,
            expiresAtEpochSec: cached.expiresAtEpochSec,
            userId: cached.userId,
            themeMode: cached.themeMode
        )
        persistence.save(cached)
    }

    public func saveSupabaseConfig(url: String, anonKey: String) {
        cached = StoredSession(
            baseUrl: cached.baseUrl,
            supabaseUrl: url.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/")),
            supabaseAnonKey: anonKey.trimmingCharacters(in: .whitespacesAndNewlines),
            accessToken: cached.accessToken,
            refreshToken: cached.refreshToken,
            expiresAtEpochSec: cached.expiresAtEpochSec,
            userId: cached.userId,
            themeMode: cached.themeMode
        )
        persistence.save(cached)
    }

    public func saveAuthTokens(
        accessToken: String,
        refreshToken: String,
        expiresAtEpochSec: Int64,
        userId: String
    ) {
        cached = StoredSession(
            baseUrl: cached.baseUrl,
            supabaseUrl: cached.supabaseUrl,
            supabaseAnonKey: cached.supabaseAnonKey,
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAtEpochSec: expiresAtEpochSec,
            userId: userId,
            themeMode: cached.themeMode
        )
        persistence.save(cached)
    }

    public func clearAuthTokens() {
        cached = StoredSession(
            baseUrl: cached.baseUrl,
            supabaseUrl: cached.supabaseUrl,
            supabaseAnonKey: cached.supabaseAnonKey,
            accessToken: "",
            refreshToken: "",
            expiresAtEpochSec: 0,
            userId: "",
            themeMode: cached.themeMode
        )
        persistence.save(cached)
    }

    public func setThemeMode(_ mode: ThemeMode) {
        cached = StoredSession(
            baseUrl: cached.baseUrl,
            supabaseUrl: cached.supabaseUrl,
            supabaseAnonKey: cached.supabaseAnonKey,
            accessToken: cached.accessToken,
            refreshToken: cached.refreshToken,
            expiresAtEpochSec: cached.expiresAtEpochSec,
            userId: cached.userId,
            themeMode: mode
        )
        persistence.save(cached)
    }
}
