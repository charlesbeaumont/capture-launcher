import AppKit
import SwiftUI

@main
struct CaptureApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            Button("Open Capture") { appDelegate.showPanel() }
                .keyboardShortcut("o")
            Button("Refresh Destinations") { appDelegate.refreshDestinations() }
                .keyboardShortcut("r")
            Divider()
            SettingsLink {
                Text("Settings…")
            }
            .keyboardShortcut(",")
            Divider()
            Button("Quit Capture") { NSApp.terminate(nil) }
                .keyboardShortcut("q")
        } label: {
            Image(nsImage: Self.menuBarIcon())
                .accessibilityLabel("Capture")
        }
        .menuBarExtraStyle(.menu)

        Settings {
            SettingsView(appDelegate: appDelegate)
        }
    }

    private static func menuBarIcon() -> NSImage {
        if let url = Bundle.main.url(forResource: "TrayIcon", withExtension: "png"),
           let image = NSImage(contentsOf: url) {
            image.isTemplate = true
            image.size = NSSize(width: 20, height: 20)
            return image
        }
        // Fallback when running unbundled from swift build
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            let pillRect = NSRect(x: 1, y: 4.5, width: 18, height: 11)
            let path = NSBezierPath(roundedRect: pillRect, xRadius: 5.5, yRadius: 5.5)
            let slotRect = NSRect(x: 5.2, y: 7.2, width: 1.8, height: 5.6)
            path.append(NSBezierPath(roundedRect: slotRect, xRadius: 0.9, yRadius: 0.9))
            path.windingRule = .evenOdd
            NSColor.black.setFill()
            path.fill()
            return true
        }
        image.isTemplate = true
        return image
    }
}
