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
    }

    public func applicationWillTerminate(_ notification: Notification) {
        controller?.stop()
    }
}
