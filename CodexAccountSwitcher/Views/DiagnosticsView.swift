import SwiftUI

struct DiagnosticsView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let installation = viewModel.installation {
                    GroupBox("已检测环境") {
                        VStack(alignment: .leading, spacing: 8) {
                            LabeledContent("Codex 应用") {
                                Text(installation.appURL?.path ?? "未找到")
                            }
                            LabeledContent("Bundle ID") {
                                Text(installation.bundleIdentifier)
                            }
                            LabeledContent("版本") {
                                Text(installation.version ?? "未知")
                            }
                            LabeledContent("认证模式") {
                                Text(installation.authMode ?? "未知")
                            }
                            LabeledContent("凭据模式") {
                                Text(installation.currentCredentialMode.title)
                            }
                            LabeledContent("Codex 主目录") {
                                Text(installation.codexHomeURL.path)
                            }
                            if !installation.issues.isEmpty {
                                Divider()
                                ForEach(installation.issues, id: \.self) { issue in
                                    Label(issue, systemImage: "exclamationmark.triangle")
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                GroupBox("最近日志") {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 6) {
                            ForEach(viewModel.recentLogs(limit: 25), id: \.self) { line in
                                Text(line)
                                    .font(.system(.caption, design: .monospaced))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                }
            }
            .padding()
        }
    }
}
