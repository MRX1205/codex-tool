import SwiftUI

struct SettingsView: View {
    private enum ManagerTab: Hashable {
        case profiles
        case general
        case diagnostics
        case advanced
    }

    @ObservedObject var viewModel: AppViewModel
    @State private var selectedTab: ManagerTab = .profiles
    @State private var pendingDelete: CodexProfile?

    var body: some View {
        TabView(selection: $selectedTab) {
            profilesTab
                .tabItem {
                    Label("档案管理", systemImage: "person.2")
                }
                .tag(ManagerTab.profiles)

            generalTab
                .tabItem {
                    Label("开始使用", systemImage: "sparkles")
                }
                .tag(ManagerTab.general)

            DiagnosticsView(viewModel: viewModel)
                .tabItem {
                    Label("诊断", systemImage: "stethoscope")
                }
                .tag(ManagerTab.diagnostics)

            advancedTab
                .tabItem {
                    Label("工具", systemImage: "hammer")
                }
                .tag(ManagerTab.advanced)
        }
        .padding()
        .sheet(item: Binding(
            get: { viewModel.activeEditorSheet },
            set: { newValue in
                if let newValue {
                    viewModel.presentEditor(newValue)
                } else {
                    viewModel.dismissEditor()
                }
            }
        )) { item in
            editorSheet(for: item)
        }
        .alert("删除档案？", isPresented: Binding(
            get: { pendingDelete != nil },
            set: { newValue in
                if !newValue {
                    pendingDelete = nil
                }
            }
        ), presenting: pendingDelete) { profile in
            Button("删除", role: .destructive) {
                viewModel.deleteProfile(profile)
                pendingDelete = nil
            }
            Button("取消", role: .cancel) {
                pendingDelete = nil
            }
        } message: { profile in
            Text("确定删除「\(profile.name)」以及它的快照目录吗？")
        }
    }

    private var generalTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Codex 账号切换器")
                    .font(.largeTitle.bold())

                Text("主窗口适合首次配置、采集账号档案、更新快照和排查问题。日常使用时，你可以直接通过菜单栏弹窗快速切换到需要的账号。")
                    .foregroundStyle(.secondary)

                GroupBox("首次使用建议") {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("先在 Codex 中手动登录你的个人账号。", systemImage: "1.circle.fill")
                        Label("回到本软件，在“档案管理”页点击“采集个人账号”。", systemImage: "2.circle.fill")
                        Label("再登录企业 / Workspace 账号，然后点击“采集企业账号”。", systemImage: "3.circle.fill")
                        Label("后续直接使用菜单栏弹窗即可快速切换。", systemImage: "4.circle.fill")
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                Toggle("登录时启动", isOn: Binding(
                    get: { viewModel.launchAtLoginEnabled },
                    set: { _ in viewModel.toggleLaunchAtLogin() }
                ))

                if let installation = viewModel.installation {
                    GroupBox("当前环境") {
                        VStack(alignment: .leading, spacing: 8) {
                            LabeledContent("已检测到 Codex") {
                                Text(installation.isInstalled ? "是" : "否")
                            }
                            LabeledContent("当前认证模式") {
                                Text(installation.authMode ?? "未知")
                            }
                            LabeledContent("凭据模式") {
                                Text(installation.currentCredentialMode.title)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                Spacer()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var profilesTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("档案管理")
                        .font(.largeTitle.bold())
                    Text("这里是完整操作区。首次配置、采集档案、刷新快照、重命名和删除都在这里完成。")
                        .foregroundStyle(.secondary)
                }

                if let recoveryMessage = viewModel.recoveryMessage {
                    Label(recoveryMessage, systemImage: "wrench.and.screwdriver")
                        .foregroundStyle(.orange)
                }

                if let errorMessage = viewModel.errorMessage {
                    Label(errorMessage, systemImage: "xmark.octagon.fill")
                        .foregroundStyle(.red)
                }

                if !viewModel.warningMessages.isEmpty {
                    ForEach(viewModel.warningMessages, id: \.self) { warning in
                        Label(warning, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                GroupBox("快捷操作") {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Button("采集个人账号") {
                                viewModel.presentEditor(.captureNew(.personal))
                            }
                            Button("采集企业账号") {
                                viewModel.presentEditor(.captureNew(.business))
                            }
                            Button("新建空档案") {
                                viewModel.presentEditor(.addEmpty)
                            }
                            Button("保存当前状态") {
                                viewModel.presentEditor(.captureNew(viewModel.recommendedCaptureType))
                            }
                        }
                        .buttonStyle(.borderedProminent)

                        Text("采集前，请先切回 Codex 并确认你已经登录到目标账号。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        Text("你可以保存多个个人账号和多个企业账号，每个账号都会作为独立档案显示额度与最近状态。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if viewModel.profiles.isEmpty {
                    GroupBox("还没有档案") {
                        Text("请先在 Codex 中登录个人账号或企业账号，然后点击上方按钮采集。采集成功后，这里会显示你的全部档案。")
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    ForEach(groupedProfiles, id: \.0) { accountType, profiles in
                        GroupBox("\(accountType.title)账号（\(profiles.count)）") {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(profiles) { profile in
                                    ProfileRowView(
                                        profile: profile,
                                        isBusy: viewModel.isBusy,
                                        isProbingQuota: viewModel.probingProfileIDs.contains(profile.id),
                                        onSwitch: {
                                            Task {
                                                await viewModel.switchToProfile(profile)
                                            }
                                        },
                                        onRefreshQuota: {
                                            Task {
                                                await viewModel.refreshQuota(for: profile)
                                            }
                                        },
                                        onRefreshSnapshot: {
                                            viewModel.presentEditor(.refresh(profile))
                                        },
                                        onOpenFolder: {
                                            viewModel.openDirectory(for: profile)
                                        },
                                        onRename: {
                                            viewModel.presentEditor(.edit(profile))
                                        },
                                        onDelete: {
                                            pendingDelete = profile
                                        }
                                    )
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
            .padding(.vertical, 8)
        }
    }

    private var advancedTab: some View {
        VStack(alignment: .leading, spacing: 16) {
            Button("打开档案存储目录", action: viewModel.openProfileStorage)
            Button("打开日志", action: viewModel.openLogs)
            Button("重新检测 Codex", action: viewModel.redetectCodex)

            Text("本软件不会绕过登录流程，只会采集和恢复你已授权的本地凭据状态。")
                .font(.footnote)
                .foregroundStyle(.secondary)

            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func editorSheet(for item: ProfileEditorSheet) -> some View {
        switch item {
        case .addEmpty:
            ProfileEditorView(
                title: "新建空档案",
                confirmTitle: "创建",
                helperText: "这会先创建档案元数据和存储目录，稍后再把已登录的 Codex 状态采集进来。",
                draft: ProfileEditorDraft(name: viewModel.suggestedProfileName(for: .custom), accountType: .custom)
            ) { draft in
                viewModel.createEmptyProfile(from: draft)
            } onCancel: {
                viewModel.dismissEditor()
            }
        case let .captureNew(accountType):
            ProfileEditorView(
                title: "保存当前状态为档案",
                confirmTitle: "保存快照",
                helperText: "请在你手动登录目标 Codex 账号后使用。应用会采集当前本地凭据状态，不会自动化登录流程。",
                draft: ProfileEditorDraft(name: defaultCaptureName(for: accountType), accountType: accountType)
            ) { draft in
                viewModel.captureCurrentState(from: draft)
            } onCancel: {
                viewModel.dismissEditor()
            }
        case let .edit(profile):
            ProfileEditorView(
                title: "编辑档案",
                confirmTitle: "保存",
                helperText: "只更新档案元数据，不修改已存储的快照。",
                draft: ProfileEditorDraft(profile: profile)
            ) { draft in
                viewModel.updateProfile(profile, from: draft)
            } onCancel: {
                viewModel.dismissEditor()
            }
        case let .refresh(profile):
            ProfileEditorView(
                title: "刷新快照",
                confirmTitle: "采集",
                helperText: "刷新此快照前，请先确保 Codex 已登录到 \(profile.name)。",
                draft: ProfileEditorDraft(profile: profile)
            ) { draft in
                viewModel.captureCurrentState(from: draft, existingProfileID: profile.id)
            } onCancel: {
                viewModel.dismissEditor()
            }
        }
    }

    private func defaultCaptureName(for accountType: AccountType) -> String {
        viewModel.suggestedProfileName(for: accountType)
    }

    private var groupedProfiles: [(AccountType, [CodexProfile])] {
        AccountType.allCases.compactMap { accountType in
            let profiles = viewModel.profiles.filter { $0.accountType == accountType }
            guard !profiles.isEmpty else { return nil }
            return (accountType, profiles)
        }
    }
}
