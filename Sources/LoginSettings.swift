import AppKit
import Combine
import ServiceManagement

final class LoginSettings: ObservableObject {
    @Published private(set) var status = SMAppService.mainApp.status
    private let service = SMAppService.mainApp
    private let configuredKey = "DidConfigureLoginItem"

    func refresh() {
        status = service.status
    }

    func registerOnFirstLaunch() {
        guard !UserDefaults.standard.bool(forKey: configuredKey) else { return }
        do {
            if service.status == .notRegistered || service.status == .notFound {
                try service.register()
            }
            UserDefaults.standard.set(true, forKey: configuredKey)
        } catch {
            if service.status == .requiresApproval {
                UserDefaults.standard.set(true, forKey: configuredKey)
            }
            NSLog("ToolBox could not register as a login item: %@", error.localizedDescription)
        }
        refresh()
    }

    func toggle() {
        do {
            switch service.status {
            case .enabled:
                try service.unregister()
            case .notRegistered, .notFound:
                try service.register()
            case .requiresApproval:
                SMAppService.openSystemSettingsLoginItems()
            @unknown default:
                SMAppService.openSystemSettingsLoginItems()
            }
            UserDefaults.standard.set(true, forKey: configuredKey)
        } catch {
            if service.status == .requiresApproval {
                SMAppService.openSystemSettingsLoginItems()
            } else {
                let alert = NSAlert()
                alert.messageText = "Couldn’t change Open ToolBox at login"
                alert.informativeText = error.localizedDescription
                alert.runModal()
            }
        }
        refresh()
    }
}
