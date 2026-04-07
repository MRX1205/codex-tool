import Foundation

struct Redactor {
    private let patterns: [(NSRegularExpression, String)]

    init() {
        self.patterns = [
            (try! NSRegularExpression(pattern: #"(?i)(bearer\s+)([A-Za-z0-9\-\._~\+\/]+=*)"#), "$1[REDACTED]"),
            (try! NSRegularExpression(pattern: #"(?i)("?(?:access_token|refresh_token|id_token|OPENAI_API_KEY|api_key|authorization|cookie)"?\s*[:=]\s*"?)([^",\s}]+)"?"#), "$1[REDACTED]"),
            (try! NSRegularExpression(pattern: #"(?i)(set-cookie\s*:\s*)(.+)"#), "$1[REDACTED]"),
            (try! NSRegularExpression(pattern: #"(?i)(token\s*[:=]\s*)([A-Za-z0-9\-\._~\+\/]+=*)"#), "$1[REDACTED]")
        ]
    }

    func redact(_ text: String) -> String {
        patterns.reduce(text) { partialResult, item in
            let range = NSRange(partialResult.startIndex..<partialResult.endIndex, in: partialResult)
            return item.0.stringByReplacingMatches(in: partialResult, options: [], range: range, withTemplate: item.1)
        }
    }

    func redact(metadata: [String: String]) -> [String: String] {
        metadata.mapValues(redact)
    }
}
