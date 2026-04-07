import Foundation

enum AppError: LocalizedError, Sendable {
    case codexNotInstalled
    case codexHomeMissing(URL)
    case requiredFileMissing(String)
    case invalidProfile(String)
    case processTerminationTimedOut
    case captureFailed(String)
    case restoreFailed(String)
    case rollbackFailed(String)
    case repositoryFailure(String)
    case keychainUnavailable(String)
    case quotaProbeFailed(String)
    case unsupportedState(String)

    var errorDescription: String? {
        switch self {
        case .codexNotInstalled:
            "未在预期位置找到 Codex.app。"
        case let .codexHomeMissing(url):
            "Codex 主目录不存在：\(url.path)"
        case let .requiredFileMissing(relativePath):
            "缺少必需的凭据文件：\(relativePath)"
        case let .invalidProfile(message):
            "该档案当前不可用：\(message)"
        case .processTerminationTimedOut:
            "Codex 未能及时退出，请手动关闭后再试。"
        case let .captureFailed(message):
            "无法采集当前 Codex 状态：\(message)"
        case let .restoreFailed(message):
            "无法恢复所选档案：\(message)"
        case let .rollbackFailed(message):
            "切换失败，且回滚过程也出现了问题：\(message)"
        case let .repositoryFailure(message):
            "无法更新档案仓库：\(message)"
        case let .keychainUnavailable(message):
            "钥匙串访问受限：\(message)"
        case let .quotaProbeFailed(message):
            "无法检测该档案的额度信息：\(message)"
        case let .unsupportedState(message):
            "不支持的状态：\(message)"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .codexNotInstalled:
            "请将 Codex.app 安装到 /Applications，或按你的环境调整检测逻辑。"
        case .processTerminationTimedOut:
            "请先手动退出 Codex，再重新尝试切换档案。"
        case .requiredFileMissing:
            "请重新登录 Codex，待本地认证文件生成后再重新采集该档案。"
        case .invalidProfile:
            "请在登录状态正常的 Codex 会话中重新采集这个档案。"
        case .captureFailed, .restoreFailed, .rollbackFailed, .repositoryFailure, .keychainUnavailable, .quotaProbeFailed, .unsupportedState, .codexHomeMissing:
            "请先查看诊断日志，确认环境正常后再重试。"
        }
    }
}
