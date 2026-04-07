import SwiftUI

enum ProfileEditorSheet: Identifiable {
    case addEmpty
    case captureNew(AccountType)
    case edit(CodexProfile)
    case refresh(CodexProfile)

    var id: String {
        switch self {
        case .addEmpty:
            "addEmpty"
        case let .captureNew(accountType):
            "captureNew-\(accountType.rawValue)"
        case let .edit(profile):
            "edit-\(profile.id.uuidString)"
        case let .refresh(profile):
            "refresh-\(profile.id.uuidString)"
        }
    }
}

struct ProfileEditorDraft: Equatable {
    var name: String
    var accountType: AccountType
    var notes: String
    var supplementalSnapshotEnabled: Bool

    init(
        name: String = "",
        accountType: AccountType = .personal,
        notes: String = "",
        supplementalSnapshotEnabled: Bool = false
    ) {
        self.name = name
        self.accountType = accountType
        self.notes = notes
        self.supplementalSnapshotEnabled = supplementalSnapshotEnabled
    }

    init(profile: CodexProfile) {
        self.name = profile.name
        self.accountType = profile.accountType
        self.notes = profile.notes ?? ""
        self.supplementalSnapshotEnabled = profile.supplementalSnapshotEnabled
    }
}

struct ProfileEditorView: View {
    let title: String
    let confirmTitle: String
    let helperText: String
    let onSave: (ProfileEditorDraft) -> Void
    let onCancel: () -> Void

    @State private var draft: ProfileEditorDraft

    init(
        title: String,
        confirmTitle: String,
        helperText: String,
        draft: ProfileEditorDraft,
        onSave: @escaping (ProfileEditorDraft) -> Void,
        onCancel: @escaping () -> Void
    ) {
        self.title = title
        self.confirmTitle = confirmTitle
        self.helperText = helperText
        self.onSave = onSave
        self.onCancel = onCancel
        _draft = State(initialValue: draft)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.title2.bold())

            Text(helperText)
                .font(.footnote)
                .foregroundStyle(.secondary)

            TextField("档案名称", text: $draft.name)

            Picker("账号类型", selection: $draft.accountType) {
                ForEach(AccountType.allCases) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)

            TextField("备注", text: $draft.notes, axis: .vertical)
                .lineLimit(3...5)

            Toggle("稍后启用 App Support 补充快照", isOn: $draft.supplementalSnapshotEnabled)

            HStack {
                Button("取消", role: .cancel, action: onCancel)
                Spacer()
                Button(confirmTitle) {
                    onSave(draft)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(draft.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(minWidth: 420)
    }
}
