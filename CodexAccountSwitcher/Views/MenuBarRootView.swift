import AppKit
import SwiftUI

struct MenuBarRootView: View {
    @ObservedObject var viewModel: AppViewModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color.blue.opacity(0.08), Color.white],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(alignment: .leading, spacing: 16) {
                header

                if let recoveryMessage = viewModel.recoveryMessage {
                    Label(recoveryMessage, systemImage: "wrench.and.screwdriver")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.orange)
                        .padding(8)
                        .background(Color.orange.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "xmark.octagon.fill")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.red)
                        .padding(8)
                        .background(Color.red.opacity(0.1))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }

                if !viewModel.warningMessages.isEmpty {
                    ForEach(viewModel.warningMessages, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.orange)
                            .padding(8)
                            .background(Color.orange.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }

                quickAccessSection
                
                Spacer(minLength: 0)
                
                actionsSection
            }
            .padding(20)
        }
        .preferredColorScheme(.light)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(viewModel.menuBarTitle)
                .font(.title2.bold())
                .foregroundStyle(Color.primary)

            HStack {
                Label(viewModel.currentPhase.displayMessage, systemImage: viewModel.isBusy ? "arrow.triangle.2.circlepath" : "checkmark.circle")
                    .foregroundStyle(viewModel.currentPhase == .failed ? .red : .blue)
                    .font(.subheadline.weight(.medium))
                Spacer()
                if viewModel.isBusy {
                    ProgressView()
                        .controlSize(.small)
                }
            }

            Text(viewModel.statusMessage)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var quickAccessSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(viewModel.profiles.isEmpty ? "首次配置" : "快速切换")
                .font(.headline)
                .foregroundStyle(Color.primary.opacity(0.8))

            if viewModel.profiles.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    Text("首次使用请先打开主窗口。在 Codex 中登录目标账号后，再采集个人或企业档案。")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack {
                        Button("采集个人账号") { openMainWindow(for: .captureNew(.personal)) }
                        Button("采集企业账号") { openMainWindow(for: .captureNew(.business)) }
                    }
                    .buttonStyle(.bordered)
                    .tint(.blue)

                    Button("打开主窗口开始配置") { openMainWindow() }
                        .buttonStyle(.borderedProminent)
                        .tint(.blue)
                }
                .padding(16)
                .background(Color.white.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        ForEach(viewModel.profiles) { profile in
                            HStack(alignment: .top, spacing: 12) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 8) {
                                        Label(profile.name, systemImage: profile.accountType.systemImage)
                                            .font(.headline)
                                            .foregroundStyle(Color.primary)

                                        Text(profile.accountType.title)
                                            .font(.caption2.weight(.bold))
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 4)
                                            .background(profile.accountType == .business ? Color.blue.opacity(0.15) : Color.teal.opacity(0.15))
                                            .foregroundStyle(profile.accountType == .business ? Color.blue : Color.teal)
                                            .clipShape(Capsule())

                                        if profile.isActive {
                                            Label("当前", systemImage: "checkmark.circle.fill")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.blue)
                                        }
                                    }

                                    Text(profile.displaySubtitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)

                                    if let identityLine = profile.identityLine {
                                        Text(identityLine)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    if let quotaSummaryLine = profile.quotaSummaryLine {
                                        Text(quotaSummaryLine)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(Color.primary.opacity(0.7))
                                    }

                                    if let quotaResetSummaryLine = profile.quotaResetSummaryLine {
                                        Text(quotaResetSummaryLine)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }

                                    if profile.requiresReauthentication {
                                        Label("该档案需要重新登录", systemImage: "exclamationmark.triangle.fill")
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.orange)
                                    } else {
                                        Label(profile.effectiveQuotaStatus.title, systemImage: profile.effectiveQuotaStatus.systemImage)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(profile.effectiveQuotaStatus == .fresh ? .blue : .secondary)
                                    }
                                }

                                Spacer(minLength: 8)

                                Button(profile.isActive ? "当前" : "切换") {
                                    Task {
                                        await viewModel.switchToProfile(profile)
                                    }
                                }
                                .disabled(viewModel.isBusy || profile.isActive)
                                .buttonStyle(.borderedProminent)
                                .tint(.blue)
                                .controlSize(.regular)
                            }
                            .padding(16)
                            .background(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .fill(Color.white.opacity(0.85))
                                    .shadow(color: Color.black.opacity(0.06), radius: 16, x: 0, y: 8)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 20, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.8), lineWidth: 1.0)
                            )
                        }
                    }
                    .padding(.vertical, 4)
                }
                .frame(maxHeight: 360)
            }
        }
    }

    private var actionsSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
                .background(Color.blue.opacity(0.1))
                .padding(.bottom, 4)

            HStack {
                Button("打开主窗口") { openMainWindow() }
                Button("保存当前状态") { openMainWindow(for: .captureNew(viewModel.recommendedCaptureType)) }
            }

            HStack {
                Button("打开档案存储目录", action: viewModel.openProfileStorage)
                Button("查看日志", action: viewModel.openLogs)
            }

            HStack {
                Button("重新检测 Codex", action: viewModel.redetectCodex)
                Button("退出") {
                    viewModel.activateApplication()
                    NSApplication.shared.terminate(nil)
                }
            }
        }
        .buttonStyle(.bordered)
        .tint(.blue)
        .controlSize(.small)
    }

    private func openMainWindow(for sheet: ProfileEditorSheet? = nil) {
        if let sheet {
            viewModel.presentEditor(sheet)
        }
        viewModel.activateApplication()
        openWindow(id: "main")
    }
}
