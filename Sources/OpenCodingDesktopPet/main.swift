import AppKit
import OpenCodingDesktopPetCore

@MainActor
private var retainedAppController: AppController?

@MainActor
private var retainedTerminationObserver: NSObjectProtocol?

@MainActor
private var retainedAppDelegate: AppLifecycleDelegate?

@MainActor
private final class AppLifecycleDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
enum OpenCodingDesktopPetApp {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let appDelegate = AppLifecycleDelegate()
        retainedAppDelegate = appDelegate
        app.delegate = appDelegate
        app.setActivationPolicy(.accessory)
        app.finishLaunching()

        let controller = AppController()
        retainedAppController = controller
        controller.start()
        retainedTerminationObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: app,
            queue: .main
        ) { _ in
            Task { @MainActor in
                controller.stop()
            }
        }

        if ProcessInfo.processInfo.arguments.contains("--show-settings")
            || ProcessInfo.processInfo.environment["OPEN_CODING_DESKTOP_PET_SHOW_SETTINGS"] == "1" {
            controller.showSettingsForAutomation()
            for delay in [0.5, 1.5] {
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    NSApp.activate(ignoringOtherApps: true)
                    controller.showSettingsForAutomation()
                }
            }
        }

        app.run()
    }
}
