import Foundation

protocol SecureLogging {
    var logFileURL: URL { get }
    func log(_ level: SecureLogger.LogLevel, _ message: String, metadata: [String: String])
    func recentEntries(limit: Int) -> [String]
}

final class SecureLogger: SecureLogging {
    enum LogLevel: String, Codable {
        case debug
        case info
        case warning
        case error
    }

    private struct LogEntry: Codable {
        var timestamp: Date
        var level: LogLevel
        var message: String
        var metadata: [String: String]
    }

    let logFileURL: URL
    private let fileManager: FileManager
    private let redactor: Redactor
    private let queue = DispatchQueue(label: "CodexAccountSwitcher.SecureLogger")
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(logFileURL: URL, fileManager: FileManager = .default, redactor: Redactor = Redactor()) {
        self.logFileURL = logFileURL
        self.fileManager = fileManager
        self.redactor = redactor
        self.encoder = JSONEncoder()
        self.encoder.dateEncodingStrategy = .iso8601
        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .iso8601
    }

    func log(_ level: LogLevel, _ message: String, metadata: [String: String] = [:]) {
        let entry = LogEntry(
            timestamp: Date(),
            level: level,
            message: redactor.redact(message),
            metadata: redactor.redact(metadata: metadata)
        )

        queue.async {
            do {
                try self.fileManager.createDirectory(at: self.logFileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                let data = try self.encoder.encode(entry)

                if self.fileManager.fileExists(atPath: self.logFileURL.path) {
                    let handle = try FileHandle(forWritingTo: self.logFileURL)
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    try handle.write(contentsOf: data)
                    try handle.write(contentsOf: Data("\n".utf8))
                } else {
                    var line = data
                    line.append(contentsOf: Data("\n".utf8))
                    try line.write(to: self.logFileURL, options: .atomic)
                }
            } catch {
                fputs("SecureLogger failed: \(error)\n", stderr)
            }
        }
    }

    func recentEntries(limit: Int = 200) -> [String] {
        queue.sync {
            guard let text = try? String(contentsOf: logFileURL) else {
                return []
            }

            let lines = text
                .split(separator: "\n")
                .suffix(limit)

            return lines.compactMap { line in
                guard let data = line.data(using: .utf8),
                      let entry = try? decoder.decode(LogEntry.self, from: data)
                else {
                    return String(line)
                }

                let timestamp = entry.timestamp.formatted(date: .abbreviated, time: .standard)
                return "\(timestamp) [\(entry.level.rawValue.uppercased())] \(entry.message)"
            }
        }
    }
}
