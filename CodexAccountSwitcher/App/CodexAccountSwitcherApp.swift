import SwiftUI

@main
struct CodexAccountSwitcherApp: App {
    @StateObject private var viewModel: AppViewModel

    init() {
        _viewModel = StateObject(wrappedValue: AppViewModel(environment: .live()))
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            SettingsView(viewModel: viewModel)
                .frame(minWidth: 980, minHeight: 700)
                .task {
                    viewModel.loadIfNeeded()
                }
        }

        MenuBarExtra(viewModel.menuBarTitle, systemImage: "person.2.badge.key") {
            MenuBarRootView(viewModel: viewModel)
                .frame(width: 420)
                .task {
                    viewModel.loadIfNeeded()
                }
        }
        .menuBarExtraStyle(.window)
    }
}
