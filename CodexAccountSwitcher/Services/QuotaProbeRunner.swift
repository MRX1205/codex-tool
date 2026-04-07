import Foundation

struct CLIExecutionResult: Sendable {
    var terminationStatus: Int32
    var standardOutput: String
    var standardError: String
}

protocol CLIProcessRunning: Sendable {
    func run(
        arguments: [String],
        environment: [String: String],
        currentDirectoryURL: URL,
        timeout: TimeInterval
    ) throws -> CLIExecutionResult
}

final class ProcessCLIExecutor: CLIProcessRunning, @unchecked Sendable {
    func run(
        arguments: [String],
        environment: [String: String],
        currentDirectoryURL: URL,
        timeout: TimeInterval
    ) throws -> CLIExecutionResult {
        let process = Process()
        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        let stdoutHandle = stdoutPipe.fileHandleForReading
        let stderrHandle = stderrPipe.fileHandleForReading

        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = arguments
        process.environment = environment
        process.currentDirectoryURL = currentDirectoryURL
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe

        var stdoutData = Data()
        var stderrData = Data()
        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            stdoutData = stdoutHandle.readDataToEndOfFile()
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .utility).async {
            stderrData = stderrHandle.readDataToEndOfFile()
            group.leave()
        }

        try process.run()

        let deadline = Date().addingTimeInterval(timeout)
        while process.isRunning && Date() < deadline {
            RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.1))
        }

        if process.isRunning {
            process.terminate()
            process.waitUntilExit()
            group.wait()
            throw AppError.quotaProbeFailed("检测超时，请稍后重试。")
        }

        process.waitUntilExit()
        group.wait()

        return CLIExecutionResult(
            terminationStatus: process.terminationStatus,
            standardOutput: String(decoding: stdoutData, as: UTF8.self),
            standardError: String(decoding: stderrData, as: UTF8.self)
        )
    }
}

final class QuotaProbeRunner: @unchecked Sendable {
    private let fileManager: FileManager
    private let logger: SecureLogging
    private let executor: CLIProcessRunning
    private let quotaService: QuotaService
    private let baseEnvironment: [String: String]
    private let preferredSearchPaths: [String]

    init(
        fileManager: FileManager = .default,
        logger: SecureLogging,
        executor: CLIProcessRunning = ProcessCLIExecutor(),
        quotaService: QuotaService = QuotaService(),
        baseEnvironment: [String: String] = ProcessInfo.processInfo.environment,
        preferredSearchPaths: [String] = []
    ) {
        self.fileManager = fileManager
        self.logger = logger
        self.executor = executor
        self.quotaService = quotaService
        self.baseEnvironment = baseEnvironment
        self.preferredSearchPaths = preferredSearchPaths
    }

    func probe(profile: CodexProfile) async throws -> QuotaProbeResult {
        try await Task.detached(priority: .userInitiated) { [self] in
            try runProbe(profile: profile)
        }.value
    }

    private func runProbe(profile: CodexProfile) throws -> QuotaProbeResult {
        if profile.requiresReauthentication {
            return QuotaProbeResult(
                derivedState: QuotaDerivedState(
                    identitySummary: profile.identitySummary,
                    maskedAccountID: profile.maskedAccountID,
                    quotaSnapshot: profile.quotaSnapshot,
                    quotaStatus: .requiresReauth,
                    quotaLastCheckedAt: profile.quotaLastCheckedAt,
                    quotaLastSource: profile.quotaLastSource
                ),
                warnings: ["该档案需要重新登录后才能检测额度。"]
            )
        }

        guard fileManager.fileExists(atPath: profile.snapshotDirectoryURL.path) else {
            throw AppError.invalidProfile("找不到档案快照目录。")
        }

        let temporaryRoot = fileManager.temporaryDirectory.appendingPathComponent("CodexAccountSwitcher-Probe-\(UUID().uuidString)", isDirectory: true)
        let temporaryCodexHome = temporaryRoot.appendingPathComponent(".codex", isDirectory: true)
        let workspaceURL = temporaryRoot.appendingPathComponent("workspace", isDirectory: true)

        defer {
            try? fileManager.removeItem(at: temporaryRoot)
        }

        try fileManager.createDirectory(at: temporaryRoot, withIntermediateDirectories: true)
        try fileManager.createDirectory(at: workspaceURL, withIntermediateDirectories: true)
        try fileManager.copyItem(at: profile.snapshotDirectoryURL, to: temporaryCodexHome)

        var environment = normalizedEnvironment(from: baseEnvironment)
        environment["CODEX_HOME"] = temporaryCodexHome.path
        environment["HOME"] = temporaryRoot.path
        environment["NO_COLOR"] = "1"

        let codexCLIPath = try resolveCodexCLIPath(using: environment)

        logger.log(.info, "Starting quota probe", metadata: [
            "profileID": profile.id.uuidString,
            "profileName": profile.name
        ])

        let result = try executor.run(
            arguments: [
                codexCLIPath,
                "exec",
                "--json",
                "--skip-git-repo-check",
                "--sandbox",
                "read-only",
                "--color",
                "never",
                "-C",
                workspaceURL.path,
                "Reply with exactly OK."
            ],
            environment: environment,
            currentDirectoryURL: workspaceURL,
            timeout: 45
        )

        let snapshotFromOutput = QuotaService.parseSnapshot(fromJSONLines: result.standardOutput)
        let snapshot = snapshotFromOutput ?? quotaService.parseLatestSnapshot(from: temporaryCodexHome.appendingPathComponent("sessions", isDirectory: true))
        let identity = QuotaService.extractIdentity(from: temporaryCodexHome.appendingPathComponent("auth.json"))

        guard let snapshot else {
            let details = [result.standardError, result.standardOutput]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first(where: { !$0.isEmpty }) ?? "没有返回可解析的额度信息。"
            throw AppError.quotaProbeFailed(details)
        }

        var warnings: [String] = []
        if result.terminationStatus != 0 {
            warnings.append("检测命令退出码为 \(result.terminationStatus)，已尽量提取额度信息。")
        }
        if !result.standardError.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            warnings.append("检测过程返回了额外诊断信息。")
        }

        logger.log(.info, "Finished quota probe", metadata: [
            "profileID": profile.id.uuidString,
            "profileName": profile.name,
            "exitCode": "\(result.terminationStatus)"
        ])

        return QuotaProbeResult(
            derivedState: QuotaDerivedState(
                identitySummary: identity.identitySummary,
                maskedAccountID: identity.maskedAccountID,
                quotaSnapshot: snapshot,
                quotaStatus: .fresh,
                quotaLastCheckedAt: snapshot.capturedAt,
                quotaLastSource: .manualProbe
            ),
            warnings: warnings
        )
    }

    private func normalizedEnvironment(from original: [String: String]) -> [String: String] {
        var environment = original
        let currentPaths = (environment["PATH"] ?? "")
            .split(separator: ":")
            .map(String.init)
            .filter { !$0.isEmpty }

        let fallbackPaths = preferredSearchPaths + [
            "/usr/local/bin",
            "/opt/homebrew/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]

        var mergedPaths: [String] = []
        for path in currentPaths + fallbackPaths where !mergedPaths.contains(path) {
            mergedPaths.append(path)
        }

        environment["PATH"] = mergedPaths.joined(separator: ":")
        return environment
    }

    private func resolveCodexCLIPath(using environment: [String: String]) throws -> String {
        let pathEntries = (environment["PATH"] ?? "")
            .split(separator: ":")
            .map(String.init)
            .filter { !$0.isEmpty }

        for directory in pathEntries {
            let candidate = URL(fileURLWithPath: directory, isDirectory: true)
                .appendingPathComponent("codex")
                .path
            if fileManager.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }

        throw AppError.quotaProbeFailed("未找到 codex 命令。请确认 Codex CLI 已安装在 /usr/local/bin 或 /opt/homebrew/bin。")
    }
}
