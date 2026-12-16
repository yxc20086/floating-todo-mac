import AppKit
import ServiceManagement

protocol LoginService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}
extension SMAppService: LoginService {}

enum LoginItem {
    // Read the OS state every time the menu opens, including changes made in System Settings.
    static func addOption(to menu: NSMenu, service: LoginService = SMAppService.mainApp) {
        let status = service.status
        let title = status == .requiresApproval ? "开机自动启动（待允许）…" : "开机自动启动"
        menu.add(title, on: status == .enabled) {
            switch service.status {
            case .requiresApproval:
                askApproval(service)
            case .enabled:
                setEnabled(false, service)
            default:
                setEnabled(true, service)
            }
        }
    }

    private static func setEnabled(_ enabled: Bool, _ service: LoginService) {
        do {
            if enabled { try service.register() } else { try service.unregister() }
        } catch {
            if enabled && service.status == .requiresApproval {
                askApproval(service)
                return
            }
            let alert = NSAlert()
            alert.messageText = enabled ? "未能开启自动启动" : "未能关闭自动启动"
            alert.informativeText = error.localizedDescription
            alert.addButton(withTitle: "打开登录项设置")
            alert.addButton(withTitle: "取消")
            NSApp.activate(ignoringOtherApps: true)
            if alert.runModal() == .alertFirstButtonReturn {
                SMAppService.openSystemSettingsLoginItems()
            }
            return
        }
        if enabled && service.status == .requiresApproval { askApproval(service) }
    }

    private static func askApproval(_ service: LoginService) {
        let alert = NSAlert()
        alert.messageText = "需要允许浮笺在登录时打开"
        alert.informativeText = "请在系统设置的登录项中允许「浮笺」，下次登录时清单就会自动显示。"
        alert.addButton(withTitle: "打开登录项设置")
        alert.addButton(withTitle: "稍后")
        alert.addButton(withTitle: "取消自动启动")
        NSApp.activate(ignoringOtherApps: true)
        switch alert.runModal() {
        case .alertFirstButtonReturn: SMAppService.openSystemSettingsLoginItems()
        case .alertThirdButtonReturn: setEnabled(false, service)
        default: break
        }
    }
}
