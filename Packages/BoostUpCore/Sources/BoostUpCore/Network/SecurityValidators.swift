import Foundation

public enum SecurityValidators {

    /// Validates API base URLs. Enforces HTTPS for all public domains; allows HTTP only for
    /// explicit local developer hosts (`localhost`, `127.0.0.1`, `10.0.2.2`).
    public static func validateServerBaseUrl(_ raw: String) -> String? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !trimmed.isEmpty else { return nil }

        let lower = trimmed.lowercased()
        let normalized: String
        if !lower.hasPrefix("http://") && !lower.hasPrefix("https://") {
            normalized = "https://\(trimmed)"
        } else {
            normalized = trimmed
        }

        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(),
              !host.isEmpty else {
            return nil
        }

        let isLocalDevHost = host == "localhost" || host == "127.0.0.1" || host == "10.0.2.2"
        if scheme == "https" { return normalized }
        if scheme == "http" && isLocalDevHost { return normalized }
        return nil
    }

    /// Strictly validates external payment checkout URLs returned by the backend.
    /// Blocks `javascript:`, `file:`, `data:`, `intent:`, and non-HTTPS URLs.
    public static func validateCheckoutUrl(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              let host = url.host?.lowercased(),
              scheme == "https",
              !host.isEmpty else {
            return nil
        }
        return trimmed
    }

    /// Mirrors BoostUp GH's backend order URL cleaning logic:
    /// - Detects TikTok's corrupted `https://(null)/` bug
    /// - Extracts clean `http(s)://` link from pasted share text
    public static func sanitizeOrderLink(_ raw: String) -> (link: String?, error: String?) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return (nil, "Enter a valid link or username.")
        }
        if trimmed.localizedCaseInsensitiveContains("(null)") {
            return (nil, "Corrupted TikTok link detected (https://(null)/...). Reopen TikTok and copy the link again.")
        }

        if let regex = try? NSRegularExpression(pattern: #"https?://[^\s<>"']+"#, options: [.caseInsensitive]),
           let match = regex.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
           let range = Range(match.range, in: trimmed) {
            let extracted = String(trimmed[range]).trimmingCharacters(in: CharacterSet(charactersIn: ".,;)]"))
            if let url = URL(string: extracted),
               let scheme = url.scheme?.lowercased(),
               (scheme == "https" || scheme == "http") {
                return (extracted, nil)
            }
        }

        if !trimmed.contains(" ") && !trimmed.contains(":") {
            return (trimmed, nil)
        }
        return (nil, "Please paste a valid https:// social link.")
    }

    /// Normalizes Ghana phone numbers to 10-digit local format (`0XXXXXXXXX`) matching
    /// BoostUp GH's `/api/auth/login-phone` contract.
    public static func normalizeGhanaPhone(_ raw: String) -> String {
        var digits = raw.filter(\.isNumber)
        if digits.count == 12 && digits.hasPrefix("233") {
            digits = "0" + digits.dropFirst(3)
        } else if digits.count == 9 {
            digits = "0" + digits
        }
        return digits
    }

    public static func formatGhs(_ amount: Double) -> String {
        String(format: "₵%.2f", locale: Locale(identifier: "en_US_POSIX"), amount)
    }

    public static func formatRate(_ service: SmmService) -> String {
        let unitLabel = service.effectiveRateUnit == 1000 ? "1K" : "\(service.effectiveRateUnit)"
        return String(format: "₵%.2f / %@", locale: Locale(identifier: "en_US_POSIX"), service.rate, unitLabel)
    }

    /// Parses multi-line Mass Order input in `service_id | link | quantity` format.
    public static func parseMassOrders(
        input: String,
        services: [SmmService]
    ) -> [MassOrderParsedLine] {
        guard !input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }

        let lines = input.components(separatedBy: .newlines)
        var results: [MassOrderParsedLine] = []

        for (idx, rawLine) in lines.enumerated() {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty { continue }

            let lineNum = idx + 1
            let parts = trimmed.split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

            if parts.count < 3 {
                results.append(MassOrderParsedLine(
                    lineNumber: lineNum,
                    raw: trimmed,
                    serviceIdQuery: parts.first ?? "",
                    matchedService: nil,
                    link: parts.count > 1 ? parts[1] : "",
                    quantity: 0,
                    estimatedCost: 0.0,
                    error: "Use format: service_id | link | quantity"
                ))
                continue
            }

            let serviceKey = parts[0]
            let rawLink = parts[1]
            let qty = Int(parts[2].replacingOccurrences(of: ",", with: ""))

            let matched = services.first { svc in
                svc.id.caseInsensitiveCompare(serviceKey) == .orderedSame ||
                (svc.apiServiceId?.caseInsensitiveCompare(serviceKey) == .orderedSame) ||
                svc.id.lowercased().hasPrefix(serviceKey.lowercased())
            }

            let sanitized = sanitizeOrderLink(rawLink)

            let error: String?
            if matched == nil {
                error = "Service '\(serviceKey)' not found in active catalog"
            } else if let linkError = sanitized.error {
                error = linkError
            } else if let qty, qty > 0, let matched {
                if qty < matched.minQuantity {
                    error = "Minimum quantity is \(matched.minQuantity)"
                } else if qty > matched.maxQuantity {
                    error = "Maximum quantity is \(matched.maxQuantity)"
                } else {
                    error = nil
                }
            } else {
                error = "Invalid quantity '\(parts[2])'"
            }

            let estimatedCost: Double
            if let matched, let qty, qty > 0 {
                estimatedCost = matched.calculateCost(quantity: qty)
            } else {
                estimatedCost = 0.0
            }

            results.append(MassOrderParsedLine(
                lineNumber: lineNum,
                raw: trimmed,
                serviceIdQuery: serviceKey,
                matchedService: matched,
                link: sanitized.link ?? rawLink,
                quantity: qty ?? 0,
                estimatedCost: estimatedCost,
                error: error
            ))
        }

        return results
    }
}
