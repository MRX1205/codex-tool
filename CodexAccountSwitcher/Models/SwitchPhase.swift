import Foundation

enum SwitchPhase: String, Codable, CaseIterable, Sendable {
    case idle
    case validatingEnvironment
    case closingCodex
    case snapshottingCurrent
    case preparingRestore
    case restoringFiles
    case restoringKeychainBindings
    case verifyingRestoredState
    case relaunchingCodex
    case completed
    case rollingBack
    case failed

    var displayMessage: String {
        switch self {
        case .idle:
            "空闲"
        case .validatingEnvironment:
            "检查环境"
        case .closingCodex:
            "正在关闭 Codex"
        case .snapshottingCurrent:
            "正在保存当前档案"
        case .preparingRestore:
            "正在准备恢复"
        case .restoringFiles:
            "正在恢复目标档案"
        case .restoringKeychainBindings:
            "正在恢复钥匙串绑定"
        case .verifyingRestoredState:
            "正在校验恢复结果"
        case .relaunchingCodex:
            "正在重新启动 Codex"
        case .completed:
            "已完成"
        case .rollingBack:
            "正在回滚"
        case .failed:
            "失败"
        }
    }

    var isTerminal: Bool {
        self == .completed || self == .failed
    }
}
