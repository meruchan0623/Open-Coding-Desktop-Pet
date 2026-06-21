import AppKit

@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: AppController?

    public override init() {
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        let controller = AppController()
        self.controller = controller
        controller.start()
        if ProcessInfo.processInfo.arguments.contains("--show-settings")
            || ProcessInfo.processInfo.environment["OPEN_CODING_DESKTOP_PET_SHOW_SETTINGS"] == "1" {
            controller.showSettingsForAutomation()
            for delay in [0.5, 1.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    NSApp.activate(ignoringOtherApps: true)
                    controller.showSettingsForAutomation()
                }
            }
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                NSApp.activate(ignoringOtherApps: true)
                controller.showSettingsForAutomation()
            }
        }
    }

    public func applicationWillTerminate(_ notification: Notification) {
        controller?.stop()
    }
}
