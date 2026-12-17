import Foundation

public final class BoostUpAuthRepository: Sendable {
    public let sessionStore: SessionStore
    public let client: BoostUpNetworkClient

    public init(sessionStore: SessionStore, client: BoostUpNetworkClient) {
        self.sessionStore = sessionStore
        self.client = client
    }

    /// Fetches public Supabase URL & anon key dynamically from `GET {baseUrl}/api/config`.
    public func ensureConfig(forceRefresh: Bool = false) async throws -> StoredSession {
        let current = await sessionStore.current()
        if !forceRefresh && current.hasSupabaseConfig {
            return current
        }

        let baseUrl = current.baseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let res = try await client.get(url: "\(baseUrl)/api/config")
        if !res.isSuccessful {
            throw ApiError(
                statusCode: res.code,
                message: client.extractErrorMessage(res, fallback: "Unable to reach \(baseUrl)/api/config")
            )
        }

        let parsed = client.parseObject(PublicConfigResponse.self, from: res.body)
        let supaUrl = parsed?.supabase?.url?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let supaAnon = parsed?.supabase?.anonKey?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if supaUrl.isEmpty || supaAnon.isEmpty {
            throw ApiError(statusCode: 500, message: "Server /api/config did not return Supabase credentials.")
        }

        await sessionStore.saveSupabaseConfig(url: supaUrl, anonKey: supaAnon)
        return await sessionStore.current()
    }

    public func updateBaseUrl(_ rawUrl: String) async throws -> StoredSession {
        guard let valid = SecurityValidators.validateServerBaseUrl(rawUrl) else {
            throw ApiError(statusCode: 400, message: "Enter a valid HTTPS server URL (e.g. https://boostupgh.com).")
        }
        await sessionStore.saveBaseUrl(valid)
        return try await ensureConfig(forceRefresh: true)
    }

    /// Ensures the stored JWT is still valid, refreshing via Supabase GoTrue if expiring within 90s.
    public func getValidSession() async throws -> StoredSession {
        let session = try await ensureConfig()
        guard session.isSignedIn else {
            throw ApiError(statusCode: 401, message: "Please sign in to continue.")
        }
        let nowSec = Int64(Date().timeIntervalSince1970)
        if session.expiresAtEpochSec > 0 && nowSec >= (session.expiresAtEpochSec - 90) && !session.refreshToken.isEmpty {
            if let refreshed = try? await refreshAccessToken(session: session) {
                return refreshed
            }
        }
        return session
    }

    private func refreshAccessToken(session: StoredSession) async throws -> StoredSession? {
        let url = "\(session.supabaseUrl)/auth/v1/token?grant_type=refresh_token"
        let res = try await client.postJson(
            url: url,
            jsonBody: ["refresh_token": session.refreshToken],
            headers: ["apikey": session.supabaseAnonKey]
        )
        if !res.isSuccessful {
            if res.code == 400 || res.code == 401 {
                await sessionStore.clearAuthTokens()
            }
            return nil
        }
        guard let dto = client.parseObject(SupabaseSessionDto.self, from: res.body),
              let token = dto.accessToken, !token.isEmpty else {
            return nil
        }
        let refresh = dto.refreshToken ?? session.refreshToken
        let uid = (dto.user?.id.isEmpty == false ? dto.user?.id : nil) ?? session.userId
        let exp = dto.expiresAt ?? (Int64(Date().timeIntervalSince1970) + (dto.expiresIn ?? 3600))
        await sessionStore.saveAuthTokens(
            accessToken: token,
            refreshToken: refresh,
            expiresAtEpochSec: exp,
            userId: uid
        )
        return await sessionStore.current()
    }

    public func loginWithPhone(rawPhone: String, password: String) async throws -> UserProfile {
        let session = try await ensureConfig()
        let normalized = SecurityValidators.normalizeGhanaPhone(rawPhone)
        guard normalized.count == 10 else {
            throw ApiError(statusCode: 400, message: "Enter a valid 10-digit Ghana phone number (e.g. 0501234567).")
        }
        guard !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ApiError(statusCode: 400, message: "Enter your password.")
        }

        let res = try await client.postJson(
            url: "\(session.baseUrl)/api/auth/login-phone",
            jsonBody: [
                "phone_number": normalized,
                "password": password
            ]
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: client.extractErrorMessage(res, fallback: "Phone sign-in failed"))
        }

        let parsed = client.parseObject(PhoneLoginResponse.self, from: res.body)
        guard let token = parsed?.session?.accessToken, !token.isEmpty else {
            throw ApiError(statusCode: 500, message: parsed?.error ?? "Invalid session response from server.")
        }
        let refresh = parsed?.session?.refreshToken ?? ""
        let uid: String
        if let u = parsed?.user?.id, !u.isEmpty {
            uid = u
        } else if let u = parsed?.session?.user?.id, !u.isEmpty {
            uid = u
        } else {
            throw ApiError(statusCode: 500, message: "Missing user ID in login response.")
        }
        let exp = parsed?.session?.expiresAt ?? (Int64(Date().timeIntervalSince1970) + (parsed?.session?.expiresIn ?? 3600))

        await sessionStore.saveAuthTokens(accessToken: token, refreshToken: refresh, expiresAtEpochSec: exp, userId: uid)
        return try await fetchProfile()
    }

    public func loginWithEmail(email: String, password: String) async throws -> UserProfile {
        let session = try await ensureConfig()
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmedEmail.contains("@"), trimmedEmail.contains(".") else {
            throw ApiError(statusCode: 400, message: "Enter a valid email address.")
        }
        guard !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw ApiError(statusCode: 400, message: "Enter your password.")
        }

        let res = try await client.postJson(
            url: "\(session.supabaseUrl)/auth/v1/token?grant_type=password",
            jsonBody: [
                "email": trimmedEmail,
                "password": password
            ],
            headers: ["apikey": session.supabaseAnonKey]
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: client.extractErrorMessage(res, fallback: "Email sign-in failed"))
        }

        guard let dto = client.parseObject(SupabaseSessionDto.self, from: res.body),
              let token = dto.accessToken, !token.isEmpty else {
            throw ApiError(statusCode: 500, message: "Invalid authentication response.")
        }
        guard let uid = dto.user?.id, !uid.isEmpty else {
            throw ApiError(statusCode: 500, message: "Missing user ID in session.")
        }
        let exp = dto.expiresAt ?? (Int64(Date().timeIntervalSince1970) + (dto.expiresIn ?? 3600))

        await sessionStore.saveAuthTokens(accessToken: token, refreshToken: dto.refreshToken ?? "", expiresAtEpochSec: exp, userId: uid)
        return try await fetchProfile()
    }

    public func registerAccount(
        fullName: String,
        email: String,
        rawPhone: String,
        password: String
    ) async throws -> String {
        let session = try await ensureConfig()
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedEmail = email.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedPhone = SecurityValidators.normalizeGhanaPhone(rawPhone)

        guard name.count >= 2 else { throw ApiError(statusCode: 400, message: "Enter your full name.") }
        guard trimmedEmail.contains("@") else { throw ApiError(statusCode: 400, message: "Enter a valid email address.") }
        guard normalizedPhone.count == 10 else { throw ApiError(statusCode: 400, message: "Enter a valid 10-digit Ghana phone number.") }
        guard password.count >= 6 else { throw ApiError(statusCode: 400, message: "Password must be at least 6 characters.") }

        let res = try await client.postJson(
            url: "\(session.supabaseUrl)/auth/v1/signup",
            jsonBody: [
                "email": trimmedEmail,
                "password": password,
                "data": [
                    "name": name,
                    "phone_number": normalizedPhone
                ]
            ],
            headers: ["apikey": session.supabaseAnonKey]
        )
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: client.extractErrorMessage(res, fallback: "Account registration failed"))
        }

        if let dto = client.parseObject(SupabaseSessionDto.self, from: res.body),
           let token = dto.accessToken, !token.isEmpty,
           let uid = dto.user?.id, !uid.isEmpty {
            let exp = dto.expiresAt ?? (Int64(Date().timeIntervalSince1970) + (dto.expiresIn ?? 3600))
            await sessionStore.saveAuthTokens(accessToken: token, refreshToken: dto.refreshToken ?? "", expiresAtEpochSec: exp, userId: uid)
            return "Account created and signed in!"
        }
        return "Account created! Check your email to verify, then sign in."
    }

    public func fetchProfile() async throws -> UserProfile {
        let session = try await getValidSession()
        let uid = session.userId.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? session.userId
        let url = "\(session.supabaseUrl)/rest/v1/profiles?id=eq.\(uid)&select=id,email,name,balance,role,phone_number,created_at&limit=1"
        let res = try await client.get(url: url, headers: supabaseHeaders(session: session))
        if res.code == 401 {
            await sessionStore.clearAuthTokens()
            throw ApiError(statusCode: 401, message: "Session expired. Please sign in again.")
        }
        if !res.isSuccessful {
            throw ApiError(statusCode: res.code, message: client.extractErrorMessage(res, fallback: "Failed to load profile"))
        }
        let list = client.parseList(UserProfile.self, from: res.body)
        return list.first ?? UserProfile(id: session.userId)
    }

    public func googleOAuthUrl(redirectTo: String = "boostupgh://auth-callback") async throws -> URL {
        let session = try await ensureConfig()
        let encodedRedirect = redirectTo.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? redirectTo
        guard let url = URL(string: "\(session.supabaseUrl)/auth/v1/authorize?provider=google&redirect_to=\(encodedRedirect)") else {
            throw ApiError(statusCode: 500, message: "Invalid Google sign-in URL.")
        }
        return url
    }

    public func completeOAuthCallback(url: URL) async throws -> UserProfile {
        let session = try await ensureConfig()
        let paramString = url.fragment ?? url.query ?? ""
        var params: [String: String] = [:]
        for pair in paramString.split(separator: "&") {
            let kv = pair.split(separator: "=", maxSplits: 1)
            if kv.count == 2 {
                let key = String(kv[0])
                let val = String(kv[1]).removingPercentEncoding ?? String(kv[1])
                params[key] = val
            }
        }

        if let err = params["error_description"] ?? params["error"] {
            throw ApiError(statusCode: 400, message: err.replacingOccurrences(of: "+", with: " "))
        }

        guard let accessToken = params["access_token"], !accessToken.isEmpty else {
            throw ApiError(statusCode: 400, message: "Google sign-in did not return a session token.")
        }
        let refreshToken = params["refresh_token"] ?? ""
        let expiresIn = Int64(params["expires_in"] ?? "") ?? 3600
        let exp = Int64(Date().timeIntervalSince1970) + expiresIn

        // Fetch authenticated user ID from Supabase GoTrue
        let userRes = try await client.get(
            url: "\(session.supabaseUrl)/auth/v1/user",
            headers: [
                "apikey": session.supabaseAnonKey,
                "Authorization": "Bearer \(accessToken)"
            ]
        )
        guard userRes.isSuccessful,
              let authUser = client.parseObject(SupabaseAuthUser.self, from: userRes.body),
              !authUser.id.isEmpty else {
            throw ApiError(statusCode: 401, message: "Could not verify Google account with server.")
        }

        await sessionStore.saveAuthTokens(
            accessToken: accessToken,
            refreshToken: refreshToken,
            expiresAtEpochSec: exp,
            userId: authUser.id
        )
        return try await fetchProfile()
    }

    public func logout() async {
        let session = await sessionStore.current()
        if session.hasSupabaseConfig && !session.accessToken.isEmpty {
            _ = try? await client.postJson(
                url: "\(session.supabaseUrl)/auth/v1/logout",
                jsonBody: [:],
                headers: supabaseHeaders(session: session)
            )
        }
        await sessionStore.clearAuthTokens()
    }

    public func vercelHeaders(session: StoredSession) -> [String: String] {
        [
            "Authorization": "Bearer \(session.accessToken)",
            "Origin": session.baseUrl
        ]
    }

    public func supabaseHeaders(session: StoredSession, prefer: String? = nil) -> [String: String] {
        var map: [String: String] = ["apikey": session.supabaseAnonKey]
        if !session.accessToken.isEmpty {
            map["Authorization"] = "Bearer \(session.accessToken)"
        }
        if let prefer, !prefer.isEmpty {
            map["Prefer"] = prefer
        }
        return map
    }
}
