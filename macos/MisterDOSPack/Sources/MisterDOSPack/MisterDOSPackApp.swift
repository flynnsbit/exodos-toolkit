import AppKit
import SwiftUI

@main
struct MisterDOSPackApp: App {
    @StateObject private var model = PackModel()
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup("MiSTer DOS Pack", id: "main") {
            ContentView(model: model)
                .onAppear {
                    appDelegate.model = model
                }
        }
        .defaultSize(width: 1120, height: 760)
        .windowResizability(.contentMinSize)

        Settings {
            SettingsView(model: model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var model: PackModel?

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let model, model.running else {
            return .terminateNow
        }
        let alert = NSAlert()
        alert.messageText = "A pack build is still running."
        alert.informativeText = "Quitting now will stop the active build and may leave partial files in your output folder."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Stop Build and Quit")
        alert.addButton(withTitle: "Keep Building")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            model.terminateIfRunning()
            return .terminateNow
        }
        return .terminateCancel
    }

    func applicationWillTerminate(_ notification: Notification) {
        model?.terminateIfRunning()
    }
}
