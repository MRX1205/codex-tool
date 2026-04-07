import Foundation
import ServiceManagement

protocol StartupLaunching {
    var isEnabled: Bool { get }
    func setEnabled(_ enabled: Bool) throws
}

final class StartupLauncher: StartupLaunching {
    var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
