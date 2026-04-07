import Foundation

enum DateFormatting {
    static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter
    }()

    static func relativeString(for date: Date?) -> String {
        guard let date else { return "从未" }
        return relativeFormatter.localizedString(for: date, relativeTo: Date())
    }
}
