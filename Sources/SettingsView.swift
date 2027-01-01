import AppKit
import KeyboardShortcuts
import SwiftUI

struct SettingsView: View {
    let appDelegate: AppDelegate

    @AppStorage(Theme.storageKey) private var themeName = ""
    @AppStorage(Theme.followSystemKey) private var followsSystem = false
    @AppStorage(Theme.lightThemeKey) private var lightThemeName = ""
    @AppStorage(Theme.darkThemeKey) private var darkThemeName = ""

    @State private var secondBrainEnabled = ProviderID.secondBrain.isEnabled
    @AppStorage(SecondBrainProvider.baseURLKey) private var secondBrainURL = SecondBrainProvider.defaultBaseURL

    @State private var marginaliaEnabled = ProviderID.marginalia.isEnabled
    @AppStorage(MarginaliaProvider.repoPathKey) private var marginaliaPath = MarginaliaProvider.defaultRepoPath
    @AppStorage(MarginaliaProvider.autoIngestKey) private var marginaliaAutoIngest = true

    @State private var fifteenFiveEnabled = ProviderID.fifteenFive.isEnabled
    @AppStorage(FifteenFive.accountKey) private var fifteenFiveAccount = ""
    @State private var signingIn = false
    @State private var signInError: String?
    @State private var signIn = FifteenFiveSignIn()

    @State private var bearEnabled = ProviderID.bear.isEnabled
    @AppStorage(BearCLI.pathKey) private var bearcliPath = BearCLI.defaultPath
    @AppStorage(DestinationStore.inboxNoteIdKey) private var inboxNoteId = DestinationStore.defaultInboxNoteId
    @AppStorage(DailyCapture.templateKey) private var uriTemplate = DailyCapture.defaultTemplate

    @State private var launchAtLogin = LaunchAtLogin.isEnabled
    @State private var launchError: String?

    /// Reads through `Theme.named`, so a theme name saved by an earlier version
    /// shows as the theme it now resolves to. `dark` limits the list to one appearance.
    private func themePicker(_ title: String, saved: Binding<String>, dark: Bool?) -> some View {
        let selection = Binding(
            get: { (dark.map { Theme.named(saved.wrappedValue, dark: $0) } ?? Theme.named(saved.wrappedValue)).name },
            set: { saved.wrappedValue = $0 }
        )
        return Picker(title, selection: selection) {
            ForEach(Theme.all.filter { dark == nil || $0.isDark == dark }) { theme in
                Text(theme.name).tag(theme.name)
            }
        }
    }

    var body: some View {
        Form {
            Section("Appearance") {
                Toggle("Match system light/dark", isOn: $followsSystem)
                if followsSystem {
                    themePicker("Light theme", saved: $lightThemeName, dark: false)
                    themePicker("Dark theme", saved: $darkThemeName, dark: true)
                } else {
                    themePicker("Theme", saved: $themeName, dark: nil)
                }
            }

            Section("Hotkey") {
                KeyboardShortcuts.Recorder("Capture", name: .toggleLauncher)
            }

            // MARK: - Destinations

            Section("Second Brain") {
                Toggle("Enable Second Brain", isOn: $secondBrainEnabled)
                    .onChange(of: secondBrainEnabled) { _, enabled in
                        ProviderID.secondBrain.setEnabled(enabled)
                        appDelegate.refreshDestinations()
                    }
                if secondBrainEnabled {
                    HStack {
                        TextField("Sidecar URL", text: $secondBrainURL, prompt: Text(SecondBrainProvider.defaultBaseURL))
                            .font(.system(.caption, design: .monospaced))
                        if secondBrainURL != SecondBrainProvider.defaultBaseURL {
                            Button("Reset") {
                                secondBrainURL = SecondBrainProvider.defaultBaseURL
                                appDelegate.refreshDestinations()
                            }
                            .controlSize(.small)
                        }
                    }
                    status(.secondBrain)
                    if appDelegate.router.pendingCount > 0 {
                        LabeledContent("Retry queue") {
                            Text("\(appDelegate.router.pendingCount) pending capture(s)")
                                .font(.caption)
                                .foregroundStyle(.orange)
                        }
                    }
                    Button("Refresh & test connection") { appDelegate.refreshDestinations() }
                    Text("Connects to a local Second Brain server (`/destinations` and `/capture-snippet`). Supports Inbox, multi-label `Tab` selection, `⌘T` kind cycling (`thought` / `thread` / `decision`), and automatic offline retry.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Marginalia") {
                Toggle("Enable Marginalia", isOn: $marginaliaEnabled)
                    .onChange(of: marginaliaEnabled) { _, enabled in
                        ProviderID.marginalia.setEnabled(enabled)
                        appDelegate.refreshDestinations()
                    }
                if marginaliaEnabled {
                    HStack {
                        TextField("Marginalia folder", text: $marginaliaPath, prompt: Text(MarginaliaProvider.defaultRepoPath))
                            .font(.system(.caption, design: .monospaced))
                        Button("Choose…") {
                            if let picked = Self.chooseFolder(initialPath: marginaliaPath) {
                                marginaliaPath = picked
                                appDelegate.refreshDestinations()
                            }
                        }
                        .controlSize(.small)
                    }
                    Toggle("Auto-ingest fetched articles into graph", isOn: $marginaliaAutoIngest)
                    status(.marginalia)
                    Button("Refresh wikis") { appDelegate.refreshDestinations() }
                    Text("Reads wikis from `config/wikis.yaml` inside your Marginalia folder. Share a URL (plus an optional note) to fetch the article locally, save it to `raw/bookmarks/`, and ingest it into the graph.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("15Five") {
                Toggle("Enable 15Five", isOn: $fifteenFiveEnabled)
                    .onChange(of: fifteenFiveEnabled) { _, enabled in
                        ProviderID.fifteenFive.setEnabled(enabled)
                        appDelegate.refreshDestinations()
                    }
                if fifteenFiveEnabled {
                    LabeledContent("Account") {
                        if signingIn {
                            ProgressView().controlSize(.small)
                        } else if fifteenFiveAccount.isEmpty {
                            Button("Sign in…") { signInToFifteenFive() }
                        } else {
                            HStack {
                                Text(fifteenFiveAccount).foregroundStyle(.secondary)
                                Button("Sign out") { signOutOfFifteenFive() }
                            }
                        }
                    }
                    if let signInError {
                        Text(signInError).font(.caption).foregroundStyle(.red)
                    }
                    status(.fifteenFive)
                    Button("Refresh 1-on-1s") { appDelegate.refreshDestinations() }
                    Text("Adds captures as talking points on your upcoming 1-on-1 agendas via 15Five MCP. Requires 15Five MCP Access and Updates enabled in Agents Hub > Integrations.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Bear") {
                Toggle("Enable Bear", isOn: $bearEnabled)
                    .onChange(of: bearEnabled) { _, enabled in
                        ProviderID.bear.setEnabled(enabled)
                        appDelegate.refreshDestinations()
                    }
                if bearEnabled {
                    HStack {
                        TextField("bearcli path", text: $bearcliPath, prompt: Text(BearCLI.defaultPath))
                            .font(.system(.caption, design: .monospaced))
                        Button("Choose…") {
                            if let picked = Self.chooseFile(initialPath: bearcliPath) {
                                bearcliPath = picked
                                appDelegate.refreshDestinations()
                            }
                        }
                        .controlSize(.small)
                    }
                    TextField("Inbox note ID", text: $inboxNoteId, prompt: Text("Optional Bear note UUID"))
                        .font(.system(.caption, design: .monospaced))
                    DisclosureGroup("Fallback Bear URL template") {
                        TextEditor(text: $uriTemplate)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 56)
                        Button("Reset to default") {
                            uriTemplate = DailyCapture.defaultTemplate
                        }
                        .controlSize(.small)
                    }
                    .font(.caption)
                    status(.bear)
                    Button("Refresh notes") { appDelegate.refreshDestinations() }
                    Text("Requires Bear 2.8+ (`bearcli`). Discovers notes tagged `#project`, `#personal`, `#person`, `#list`, or `#agenda` and appends captures verbatim.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Toggle("Launch at Login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        if let error = LaunchAtLogin.setEnabled(newValue) {
                            launchError = error.localizedDescription
                            launchAtLogin = LaunchAtLogin.isEnabled
                        } else {
                            launchError = nil
                        }
                    }
                if let launchError {
                    Text(launchError)
                        .font(.caption)
                        .foregroundStyle(.red)
                } else if LaunchAtLogin.requiresApproval {
                    Text("Open System Settings → General → Login Items to enable.")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
        }
        .formStyle(.grouped)
        .frame(minWidth: 560, idealWidth: 560, maxWidth: 560, minHeight: 520, idealHeight: 680)
    }

    private func status(_ id: ProviderID) -> some View {
        let state = appDelegate.store.state(id)
        return LabeledContent("Status") {
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(state.destinations.count) destinations")
                if let refreshed = state.lastRefresh {
                    Text("refreshed \(refreshed.formatted(date: .omitted, time: .standard))")
                        .foregroundStyle(.secondary)
                } else if id.isEnabled {
                    Text("not refreshed yet")
                        .foregroundStyle(.orange)
                }
                if let error = state.lastError {
                    Text(error)
                        .foregroundStyle(.red)
                        .lineLimit(3)
                }
            }
            .font(.caption)
        }
    }

    private func signInToFifteenFive() {
        signingIn = true
        signInError = nil
        Task {
            defer { signingIn = false }
            do {
                try await signIn.run()
                await appDelegate.fifteenFive.reset()
                let whoami = try? await appDelegate.fifteenFive.callTool(name: "whoami", arguments: MCPJSON(value: [String: Any]()))
                fifteenFiveAccount = Self.accountName(whoami?.value) ?? "Signed in"
                fifteenFiveEnabled = true
                ProviderID.fifteenFive.setEnabled(true)
                appDelegate.refreshDestinations()
            } catch FifteenFive.AuthError.cancelled {
            } catch {
                signInError = String(describing: error)
            }
        }
    }

    private func signOutOfFifteenFive() {
        Task {
            await FifteenFiveTokens.shared.clear()
            await appDelegate.fifteenFive.reset()
            fifteenFiveAccount = ""
            fifteenFiveEnabled = false
            ProviderID.fifteenFive.setEnabled(false)
            appDelegate.refreshDestinations()
        }
    }

    private static func accountName(_ value: Any?) -> String? {
        guard let dict = value as? [String: Any] else { return value as? String }
        let user = dict["you"] as? [String: Any] ?? dict
        for key in ["full_name", "name", "display_name", "email"] {
            if let name = user[key] as? String, !name.isEmpty { return name }
        }
        return nil
    }

    private static func chooseFolder(initialPath: String) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let expanded = (initialPath as NSString).expandingTildeInPath
        if FileManager.default.fileExists(atPath: expanded) {
            panel.directoryURL = URL(fileURLWithPath: expanded)
        }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return abbreviatingHome(url.path)
    }

    private static func chooseFile(initialPath: String) -> String? {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        let expanded = (initialPath as NSString).expandingTildeInPath
        let dir = (expanded as NSString).deletingLastPathComponent
        if FileManager.default.fileExists(atPath: dir) {
            panel.directoryURL = URL(fileURLWithPath: dir)
        }
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return url.path
    }

    private static func abbreviatingHome(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path == home { return "~" }
        if path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}
