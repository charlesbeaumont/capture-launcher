<div align="center">
  <img src="./Resources/AppIcon-1024.png" alt="Capture" width="120" height="120" />
  <h1>Capture</h1>
  <p>
    A fast, single-purpose macOS overlay launcher for instant thought &amp; URL capture.<br />
    Hotkey → type → Enter → gone. Routes verbatim into <strong>Second Brain</strong>, <strong>Marginalia</strong>, <strong>15Five</strong>, and <strong>Bear</strong>.
  </p>
  <p>
    <a href="https://github.com/charlesbeaumont/capture-launcher/releases">
      <img src="https://img.shields.io/github/v/release/charlesbeaumont/capture-launcher?display_name=tag&style=flat-square&color=0F2540" alt="Latest Release" />
    </a>
    <img src="https://img.shields.io/badge/macOS-Apple%20Silicon-0F2540?style=flat-square" alt="macOS" />
    <img src="https://img.shields.io/badge/Swift%206-SwiftUI%20%2B%20AppKit-0F2540?style=flat-square" alt="Swift 6" />
    <img src="https://img.shields.io/badge/Latency-%3C1%20ms%20filter-0F2540?style=flat-square" alt="Latency" />
  </p>
</div>

<br />

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="./docs/assets/screenshot-dark.png">
  <source media="(prefers-color-scheme: light)" srcset="./docs/assets/screenshot-light.png">
  <img alt="Capture Launcher" src="./docs/assets/screenshot-light.png">
</picture>

## Highlights

- **Speed is the product (`< 1 ms` filtering):** Destinations live in memory with per-provider JSON caches, zero I/O on the keystroke path, and optimistic writes — the bar hides immediately while filing runs behind it.
- **Multi-label inline tagging & snippet kinds:** Press **`Tab`** in the picker to queue multiple Second Brain labels inline on the same line (capped width with ellipsis, zero height jump), **`Backspace`** on an empty query to undo, and **`⌘T`** to cycle `thought` → `● thread` → `◆ decision`.
- **Modular, toggleable destinations:** Enable only the destinations you actually use in **Settings (`⌘,`)** — disabled destinations and their shortcuts disappear completely from the picker:
  - **Second Brain:** Live discovery via `GET /destinations` (`person`, `project`, `personal`, `topic`), atomic multi-label capture via `POST /capture-snippet`, and automatic offline retry spooling.
  - **Marginalia:** Reads isolated wikis dynamically from `config/wikis.yaml`; pasting a URL (with an optional note) floats Marginalia wikis to the top and hands off to `scripts/capture_url.py` for local article extraction, graph ingestion, and QMD refresh.
  - **15Five:** Adds talking points to your upcoming 1-on-1 agendas via 15Five's MCP server (OAuth PKCE stored in macOS Keychain).
  - **Bear:** Optional `bearcli` integration for notes tagged `#project`, `#personal`, `#person`, `#list`, or `#agenda`.
- **15 shared colour schemes:** Synced verbatim with Second Brain (`Ember Dark/Light`, `Washi Bengara`, `Kyoto Matcha`, `Kanagawa Wave/Lotus`, `Catppuccin Latte/Mocha`, `Things Paper`, `Claude Warm`, `Rosé Pine Dawn/Moon`, `Linear Dark`, `Tokyo Night`, `Nord Soft`) plus Follow System light/dark pairing.
- **Never loses a capture:** Second Brain failures spool to `~/Library/Application Support/Capture/pending-captures.jsonl` and replay idempotently on reconnect (`requestId` deduplication); 15Five failures park in Inbox; Marginalia failures log to `failed-wiki-urls.jsonl` with failure notifications.
- **Native macOS menu-bar app:** Non-activating `NSPanel`, no Dock icon, no background daemons, custom Kon-on-Shironeri woodblock app & template menu-bar icon.

## Project Layout

```text
Package.swift           SwiftPM package definition (Swift 6, KeyboardShortcuts)
Makefile                Build, bundle, install, release (.dmg/.zip), and icon targets
project.yml             XcodeGen project spec (optional Xcode workflow)
Sources/
  CaptureApp.swift      @main MenuBarExtra (custom template tray icon) + Settings scene
  AppDelegate.swift     Global hotkey, single-lifetime NSPanel lifecycle, refresh/spool replay
  LauncherPanel.swift   Non-activating AppKit NSPanel preserving focus & hover invariants
  LauncherModel.swift   @Observable stage machine (compose → route, multi-pick, URL boost)
  LauncherView.swift    Two-stage SwiftUI bar with inline fixed-height multi-pick chips
  DestinationListView.swift  Fixed 8-row viewport with themed chips & ✓ selection indicator
  DestinationStore.swift     Merged per-provider cache, refresh state, and MRU ranking
  DestinationRanker.swift    Pure sub-millisecond fuzzy + kind + recency + MRU ranker
  CaptureRouter.swift        Optimistic write orchestration & failure fallbacks
  PendingCaptureSpool.swift  Local JSONL retry queue for offline Second Brain captures
  Theme.swift                15 colour schemes synced with Second Brain
  SettingsView.swift         Per-destination toggles, folder/file pickers, and themes
  Destinations/              SecondBrainProvider, MarginaliaProvider, FifteenFive*, BearProvider
Resources/              AppIcon-1024.png, AppIcon.icns, TrayIcon.png
scripts/
  icon-capture.swift    CoreGraphics woodblock/washi icon & tray generator
  package-release.sh    Packages dist/Capture-*-macos-*.dmg, .zip, and SHA256SUMS.txt
```

## Install

### Download prebuilt macOS app (Apple Silicon)

1. Download **`Capture-*-macos-arm64.dmg`** from [GitHub Releases](https://github.com/charlesbeaumont/capture-launcher/releases).
2. Drag **`Capture.app`** into **`Applications`**.
3. _(First launch — ad-hoc signed OSS build)_ Clear macOS quarantine once, then launch:
   ```sh
   xattr -cr /Applications/Capture.app
   open /Applications/Capture.app
   ```

### Build & install from source

Requires macOS 26+ (Apple Silicon) and Xcode installed (for Swift 6 + SwiftUI macro plugins):

```sh
git clone https://github.com/charlesbeaumont/capture-launcher.git
cd capture-launcher
make open          # Builds release Capture.app, installs to /Applications/Capture.app, and launches it
```

## Agent / New-Mac Setup Guide

If you are setting up Capture on a new Mac (or asking an AI agent to install and verify it), follow these exact steps:

1. **Install the app (pick one):**
   - **Prebuilt release (fastest, no Xcode needed):**
     ```sh
     gh release download --repo charlesbeaumont/capture-launcher --pattern 'Capture-*-macos-arm64.zip' --dir /tmp
     unzip -qo /tmp/Capture-*-macos-arm64.zip -d /tmp/capture-unpack
     rm -rf /Applications/Capture.app
     ditto /tmp/capture-unpack/Capture.app /Applications/Capture.app
     xattr -cr /Applications/Capture.app
     open /Applications/Capture.app
     ```
   - **Or from source:**
     ```sh
     git clone https://github.com/charlesbeaumont/capture-launcher.git ~/Workspace/capture-launcher
     cd ~/Workspace/capture-launcher
     make open
     ```
2. **Verify connected destinations:**
   - **Second Brain:** Confirm the local sidecar responds before testing captures:
     ```sh
     curl -fsS http://127.0.0.1:1234/destinations | head -c 200
     ```
     *(If down, install/start `/Applications/Second Brain.app` first.)*
   - **Marginalia:** Confirm `~/Workspace/marginalia/config/wikis.yaml` and `~/Workspace/marginalia/scripts/capture_url.py` exist (or set your custom path in **Settings → Marginalia → Choose…**).
3. **Configure in Settings (`⌘,` from the menu bar icon):**
   - Toggle on only the destinations you use (**Second Brain**, **Marginalia**, **15Five**, **Bear**).
   - Pick your preferred theme (or enable **Match system light/dark**).
   - Enable **Launch at Login** if desired.
4. **Verify destination caches populated:**
   ```sh
   ls -la ~/Library/Application\ Support/Capture/
   ```
   You should see `destinations-secondBrain.json` (and `destinations-marginalia.json` if Marginalia is enabled), and pressing **`⌃⌘Space`** should open the bar immediately.

## Destinations & Configuration

Open **Settings…** (`⌘,`) from the menu bar icon. Every destination has an **Enable** toggle — its fields stay hidden when turned off:

- **Second Brain:** Connects to your local Based sidecar (default `http://127.0.0.1:1234`). Discovers `person`, `project` (work), `personal` (personal projects), and `topic`. Empty `Enter` sends to **Inbox** (`unassigned: true`).
- **Marginalia:** Point to your Marginalia folder (default `~/Workspace/marginalia`) via **Choose…**. Reads wikis from `config/wikis.yaml`. Pasting a URL (plus optional commentary) floats Marginalia wikis directly under Inbox; selecting one invokes `scripts/capture_url.py` in the background to fetch the article locally, save to `raw/bookmarks/`, ingest into the graph, lint, and refresh QMD.
- **15Five:** Click **Sign in…** to complete OAuth PKCE in your browser (credentials stay in macOS Keychain). Requires 15Five MCP **Access** and **Updates** enabled in *Agents Hub → Integrations*.
- **Bear:** Point to `bearcli` (default `/Applications/Bear.app/Contents/MacOS/bearcli`) and optionally enter your Bear Inbox note UUID.

## Keyboard Shortcuts

| Key | Stage | Action |
| --- | --- | --- |
| `⌃⌘Space` | Global | Toggle Capture bar (rebindable in Settings) |
| `Enter` | Compose | Move to destination picker |
| `Shift+Enter` | Compose | Insert newline (grows up to 5 lines) |
| `⌘T` | Compose / Route | Cycle Second Brain kind (`thought` → `● thread` → `◆ decision`) |
| `↑` `↓` | Route | Move selection |
| `Tab` | Route | Toggle highlighted Second Brain label (multi-pick) |
| `Backspace` | Route (empty query) | Remove last selected label chip |
| `Enter` | Route | File capture (empty query → Inbox if enabled) |
| `Esc` | Route → Compose | Back to editing; `Esc` again hides the bar |

## Development & Releasing

```sh
make build         # Debug build via SwiftPM
make app           # Build release build/Capture.app (ad-hoc signed)
make install       # Build & install /Applications/Capture.app
make open          # Build, install, and launch /Applications/Capture.app
make icon          # Regenerate AppIcon-1024.png, AppIcon.icns, TrayIcon.png & docs/icon.png
make release       # Package dist/Capture-*-macos-arm64.dmg, .zip & SHA256SUMS.txt
```

Pushing a version tag (`git tag v1.0.0 && git push origin v1.0.0`) also runs `.github/workflows/release.yml` to build and publish release artifacts automatically.

Logs live in `~/Library/Logs/Capture/routings.jsonl`; offline retry queues and failed captures live in `~/Library/Application Support/Capture/`.

## License

[MIT](LICENSE).
