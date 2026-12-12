import AppKit
import KeyboardShortcuts
import SwiftUI

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: LauncherPanel?
    let secondBrain = SecondBrainProvider()
    let marginalia = MarginaliaProvider()
    let bear = BearCLI()
    let fifteenFive = NativeMCPClient(endpoint: FifteenFive.mcpEndpoint) { forceRefresh in
        try await FifteenFiveTokens.shared.accessToken(forceRefresh: forceRefresh)
    }
    private(set) lazy var store = DestinationStore(providers: [
        secondBrain,
        marginalia,
        FifteenFiveProvider(mcp: fifteenFive),
        BearProvider(bear: bear),
    ])
    private(set) lazy var router = CaptureRouter(secondBrain: secondBrain, bear: bear, store: store)

    nonisolated func applicationDidFinishLaunching(_ notification: Notification) {
        MainActor.assumeIsolated { configure() }
    }

    private func configure() {
        NSApp.setActivationPolicy(.accessory)

        store.loadCache()
        refreshDestinations()

        KeyboardShortcuts.onKeyUp(for: .toggleLauncher) { [weak self] in
            self?.togglePanel()
        }

        // Dev affordance for scripts/dev.sh and headless UI checks.
        if CommandLine.arguments.contains("--show-on-launch") {
            showPanel()
        }
    }

    func refreshDestinations() {
        store.refresh()
        if ProviderID.secondBrain.isEnabled {
            router.drainPendingCaptures()
        }
    }

    func togglePanel() {
        if panel?.isVisible == true {
            hidePanel()
        } else {
            showPanel()
        }
    }

    func showPanel() {
        refreshDestinations() // off the hot path; picker renders from memory
        let panel = ensurePanel()
        let model = LauncherModel(
            store: store,
            router: router,
            onFinish: { [weak self] in
                self?.hidePanel()
            }
        )
        panel.setContent(LauncherView(
            model: model,
            // Resolved per show: picks up a Settings change or a system
            // light/dark flip without any observer.
            theme: Theme.current,
            onHeightChange: { [weak self] height in
                self?.panel?.resize(toHeight: height)
            }
        ))
        // Reset from the previous session's height so a route-stage height
        // never leaks into the next show.
        panel.resize(toHeight: LauncherPanel.seedHeight)
        positionPanel(panel)
        // Activate BEFORE ordering front. Taking key without activating leaves
        // the previously-focused app active but with no key window anywhere in
        // its process — and hover, tooltips and cursor rects all hang off
        // .activeInKeyWindow tracking areas, so all three die at once until our
        // panel is destroyed. That is the multi-day hover bug. Under .accessory
        // there is no Dock icon and no menu bar, so activating is invisible.
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func hidePanel() {
        guard let panel, panel.isVisible else { return } // double-hide benign
        // Hide is EXACTLY orderOut — nothing else. This is the Spotlight /
        // Alfred / Raycast model: activate on show, orderOut on hide, and let
        // AppKit's own app-switching machinery return the previous app.
        //
        // Still FORBIDDEN in this path: makeFirstResponder(nil) before orderOut
        // (kills native key return, 100% reproducible) and
        // becomesKeyOnlyIfNeeded=true (makes key return flaky).
        panel.orderOut(nil)
    }

    /// The one panel for the app's lifetime — see LauncherPanel's doc comment
    /// for why it must never be recreated per show.
    private func ensurePanel() -> LauncherPanel {
        if let panel { return panel }
        let created = LauncherPanel()
        panel = created
        // NO resign-key observer, and hidesOnDeactivate stays false: the bar
        // persists when focus is lost. Only Esc, Enter and the hotkey hide it,
        // all of which funnel through hidePanel().
        return created
    }

    private func positionPanel(_ panel: NSPanel) {
        guard let screen = NSScreen.main else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        let x = visible.midX - size.width / 2
        let y = visible.maxY - (visible.height * 0.28) - size.height
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}
