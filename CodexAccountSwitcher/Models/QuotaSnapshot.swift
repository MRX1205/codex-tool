import Foundation

enum QuotaStatus: String, Codable, CaseIterable, Sendable {
    case fresh
    case stale
    case unavailable
    case requiresReauth
    case probing

    var title: String {
        switch self {
        case .fresh:
            "最新"
        case .stale:
            "最近一次"
        case .unavailable:
            "暂无数据"
        case .requiresReauth:
            "需要重新登录"
        case .probing:
            "检测中"
        }
    }

    var systemImage: String {
        switch self {
        case .fresh:
            "checkmark.circle.fill"
        case .stale:
            "clock.arrow.circlepath"
        case .unavailable:
            "questionmark.circle"
        case .requiresReauth:
            "exclamationmark.triangle.fill"
        case .probing:
            "arrow.triangle.2.circlepath"
        }
    }
}

enum QuotaSnapshotSource: String, Codable, CaseIterable, Sendable {
    case capture
    case switchRestore
    case liveRefresh
    case manualProbe

    var title: String {
        switch self {
        case .capture:
            "采集快照"
        case .switchRestore:
            "切换完成"
        case .liveRefresh:
            "当前会话"
        case .manualProbe:
            "手动检测"
        }
    }
}

struct QuotaCredits: Codable, Hashable, Sendable {
    var hasCredits: Bool
    var unlimited: Bool
    var balance: Double?

    var displayTitle: String? {
        if unlimited {
            return "无限额度"
        }
        if let balance {
            return "余额 \(String(format: "%.2f", balance))"
        }
        return hasCredits ? "按余额计费" : nil
    }
}

struct QuotaWindow: Codable, Hashable, Sendable {
    var windowMinutes: Int
    var usedPercent: Double
    var resetsAt: Date?

    var remainingPercent: Double {
        max(0, 100 - usedPercent)
    }

    var windowTitle: String {
        switch windowMinutes {
        case 300:
            "5 小时额度"
        case 10080:
            "周额度"
        default:
            "\(windowMinutes) 分钟额度"
        }
    }

    var shortWindowTitle: String {
        switch windowMinutes {
        case 300:
            "5 小时"
        case 10080:
            "周"
        default:
            "\(windowMinutes) 分钟"
        }
    }

    var usedPercentText: String {
        "\(Int(usedPercent.rounded()))%"
    }

    func resetDescription(relativeTo referenceDate: Date = Date()) -> String {
        guard let resetsAt else { return "重置时间未知" }
        let relative = DateFormatting.relativeFormatter.localizedString(for: resetsAt, relativeTo: referenceDate)
        return "\(relative)重置"
    }
}

struct QuotaSnapshot: Codable, Hashable, Sendable {
    var planType: String?
    var credits: QuotaCredits?
    var primaryWindow: QuotaWindow?
    var secondaryWindow: QuotaWindow?
    var capturedAt: Date

    var planDisplayTitle: String {
        switch planType?.lowercased() {
        case "team":
            return "团队"
        case "plus":
            return "Plus"
        case "enterprise":
            return "企业"
        case "pro":
            return "Pro"
        case let value?:
            return value.uppercased()
        default:
            return "未知套餐"
        }
    }
}

struct QuotaDerivedState: Sendable {
    var identitySummary: String?
    var maskedAccountID: String?
    var quotaSnapshot: QuotaSnapshot?
    var quotaStatus: QuotaStatus
    var quotaLastCheckedAt: Date?
    var quotaLastSource: QuotaSnapshotSource?
}

struct QuotaProbeResult: Sendable {
    var derivedState: QuotaDerivedState
    var warnings: [String]
}
