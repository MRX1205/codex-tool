import Foundation

final class QuotaService {
    private let fileManager: FileManager

    init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    func deriveState(from codexHomeURL: URL, source: QuotaSnapshotSource) -> QuotaDerivedState {
        let identity = Self.extractIdentity(from: codexHomeURL.appendingPathComponent("auth.json"))
        let sessionsDirectory = codexHomeURL.appendingPathComponent("sessions", isDirectory: true)
        let snapshot = parseLatestSnapshot(from: sessionsDirectory)

        return QuotaDerivedState(
            identitySummary: identity.identitySummary,
            maskedAccountID: identity.maskedAccountID,
            quotaSnapshot: snapshot,
            quotaStatus: snapshot == nil ? .unavailable : .fresh,
            quotaLastCheckedAt: snapshot?.capturedAt,
            quotaLastSource: snapshot == nil ? nil : source
        )
    }

    func parseLatestSnapshot(from sessionsDirectory: URL) -> QuotaSnapshot? {
        Self.parseLatestSnapshot(from: sessionsDirectory, fileManager: fileManager)
    }

    static func parseLatestSnapshot(from sessionsDirectory: URL, fileManager: FileManager = .default) -> QuotaSnapshot? {
        guard fileManager.fileExists(atPath: sessionsDirectory.path) else {
            return nil
        }

        let enumerator = fileManager.enumerator(
            at: sessionsDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        )

        let candidates: [URL] = (enumerator?.allObjects as? [URL] ?? [])
            .filter { $0.pathExtension == "jsonl" }
            .sorted {
                let lhsDate = (try? $0.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                let rhsDate = (try? $1.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
                return lhsDate > rhsDate
            }

        for fileURL in candidates.prefix(12) {
            guard let data = try? Data(contentsOf: fileURL, options: .mappedIfSafe) else {
                continue
            }

            let lines = String(decoding: data, as: UTF8.self)
                .split(whereSeparator: \.isNewline)
                .reversed()

            for line in lines {
                if let snapshot = parseSnapshot(fromJSONLine: String(line)) {
                    return snapshot
                }
            }
        }

        return nil
    }

    static func parseSnapshot(fromJSONLines output: String) -> QuotaSnapshot? {
        output
            .split(whereSeparator: \.isNewline)
            .reversed()
            .compactMap { parseSnapshot(fromJSONLine: String($0)) }
            .first
    }

    static func extractIdentity(from authURL: URL) -> (identitySummary: String?, maskedAccountID: String?) {
        guard
            let data = try? Data(contentsOf: authURL),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return (nil, nil)
        }

        let authMode = json["auth_mode"] as? String
        let tokens = json["tokens"] as? [String: Any]
        let accountID = tokens?["account_id"] as? String
        let maskedAccountID = accountID.map(maskAccountID)

        let summary: String?
        if let authMode, !authMode.isEmpty {
            summary = "\(authMode.uppercased()) 登录"
        } else if maskedAccountID != nil {
            summary = "已绑定账号"
        } else {
            summary = nil
        }

        return (summary, maskedAccountID)
    }

    private static func parseSnapshot(fromJSONLine line: String) -> QuotaSnapshot? {
        guard
            let data = line.data(using: .utf8),
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        if
            let payload = json["payload"] as? [String: Any],
            (payload["type"] as? String) == "token_count",
            let rateLimits = payload["rate_limits"] as? [String: Any]
        {
            let capturedAt = (json["timestamp"] as? String).flatMap(Self.parseISO8601Date) ?? Date()
            return snapshot(from: rateLimits, capturedAt: capturedAt)
        }

        return nil
    }

    private static func snapshot(from dictionary: [String: Any], capturedAt: Date) -> QuotaSnapshot? {
        let primary = parseWindow(dictionary["primary"])
        let secondary = parseWindow(dictionary["secondary"])
        let credits = parseCredits(dictionary["credits"])
        let planType = dictionary["plan_type"] as? String

        guard primary != nil || secondary != nil || planType != nil || credits != nil else {
            return nil
        }

        return QuotaSnapshot(
            planType: planType,
            credits: credits,
            primaryWindow: primary,
            secondaryWindow: secondary,
            capturedAt: capturedAt
        )
    }

    private static func parseWindow(_ value: Any?) -> QuotaWindow? {
        guard let dictionary = value as? [String: Any] else {
            return nil
        }

        let minutes = intValue(dictionary["window_minutes"])
        let usedPercent = doubleValue(dictionary["used_percent"])
        let resetsAt = dictionary["resets_at"].flatMap(dateFromEpochSeconds)

        guard let minutes else {
            return nil
        }

        return QuotaWindow(
            windowMinutes: minutes,
            usedPercent: usedPercent ?? 0,
            resetsAt: resetsAt
        )
    }

    private static func parseCredits(_ value: Any?) -> QuotaCredits? {
        guard let dictionary = value as? [String: Any] else {
            return nil
        }

        return QuotaCredits(
            hasCredits: (dictionary["has_credits"] as? Bool) ?? false,
            unlimited: (dictionary["unlimited"] as? Bool) ?? false,
            balance: doubleValue(dictionary["balance"])
        )
    }

    private static func intValue(_ value: Any?) -> Int? {
        switch value {
        case let number as NSNumber:
            return number.intValue
        case let string as String:
            return Int(string)
        default:
            return nil
        }
    }

    private static func doubleValue(_ value: Any?) -> Double? {
        switch value {
        case let number as NSNumber:
            return number.doubleValue
        case let string as String:
            return Double(string)
        default:
            return nil
        }
    }

    private static func dateFromEpochSeconds(_ value: Any?) -> Date? {
        guard let seconds = doubleValue(value) else {
            return nil
        }
        return Date(timeIntervalSince1970: seconds)
    }

    private static func parseISO8601Date(_ value: String) -> Date? {
        ISO8601DateFormatter().date(from: value)
    }

    private static func maskAccountID(_ rawValue: String) -> String {
        guard rawValue.count > 8 else {
            return rawValue
        }
        let prefix = rawValue.prefix(4)
        let suffix = rawValue.suffix(4)
        return "\(prefix)••••\(suffix)"
    }
}
