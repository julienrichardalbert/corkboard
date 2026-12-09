import SwiftUI
import AppKit

/// Owns the board and the quick-add bar for the life of the app.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = BoardStore()
    private(set) lazy var quickAdd = QuickAddController(store: store)

    func applicationDidFinishLaunching(_ notification: Notification) {
        _ = quickAdd   // registers the global shortcut
    }

    /// Keep running after the board window is closed, so quick add still works.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct CorkboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Corkboard", id: "main") {
            BoardView()
                .environment(appDelegate.store)
                .frame(minWidth: 960, minHeight: 520)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1200, height: 720)
        .commands {
            // Replace File > New with "New Task" (⌘N).
            CommandGroup(replacing: .newItem) {
                Button("New Task") { appDelegate.store.editor = .new(.todo) }
                    .keyboardShortcut("n")
                Button("Quick Add…  \(QuickAddController.shortcutDescription)") {
                    appDelegate.quickAdd.show()
                }
            }
        }

        MenuBarExtra("Corkboard", systemImage: "square.stack") {
            MenuBarContent(appDelegate: appDelegate)
        }

        Settings {
            SettingsView()
                .environment(appDelegate.store)
        }
    }
}

/// The menu under Corkboard's menu-bar icon.
private struct MenuBarContent: View {
    let appDelegate: AppDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Quick Add…  \(QuickAddController.shortcutDescription)") {
            appDelegate.quickAdd.show()
        }
        Button("Open Board") {
            NSApp.activate(ignoringOtherApps: true)
            openWindow(id: "main")
        }
        Divider()
        Button("Quit Corkboard") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }
}
