import SwiftUI

struct LauncherView: View {
    @Bindable var model: LauncherModel

    /// Resolved by the caller, not read from the environment. `LauncherPanel`
    /// pins its own appearance to the theme's darkness, so `colorScheme` in
    /// here reports the theme back at us rather than the system setting.
    let theme: Theme
    let onHeightChange: (CGFloat) -> Void

    private enum Field { case compose, query }
    @FocusState private var focus: Field?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch model.stage {
            case .compose:
                composeStage
            case .route:
                routeStage
            }
        }
        .frame(width: LauncherPanel.width, alignment: .leading)
        .background(theme.background)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .fixedSize(horizontal: false, vertical: true)
        .background(
            GeometryReader { geom in
                Color.clear
                    .preference(key: HeightKey.self, value: geom.size.height)
            }
        )
        .onPreferenceChange(HeightKey.self) { newHeight in
            onHeightChange(newHeight)
        }
        .onExitCommand { model.escape() }
        .onAppear { focus = .compose }
        .onChange(of: model.stage) {
            let target: Field = model.stage == .route ? .query : .compose
            DispatchQueue.main.async { focus = target }
        }
    }

    // MARK: - Compose stage

    private var composeStage: some View {
        HStack(alignment: .top, spacing: 12) {
            TextField("", text: $model.composeText, axis: .vertical)
                .textFieldStyle(.plain)
                .font(theme.font(size: 22).weight(.light))
                .foregroundStyle(theme.foreground)
                .tint(theme.accent)
                .lineLimit(1...5)
                .focused($focus, equals: .compose)
                .placeholder(model.composePlaceholder,
                             when: model.composeText.isEmpty,
                             theme: theme, size: 22)
                .onKeyPress(phases: .down) { press in
                    handleComposeKey(press)
                }
            if let badge = model.snippetKind.badgeLabel {
                kindBadge(badge)
                    .padding(.top, 5)
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 18)
    }

    private func handleComposeKey(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .return {
            if press.modifiers.contains(.shift) {
                model.composeText.append("\n")
                return .handled
            }
            model.submitCompose()
            return .handled
        }
        if isKindCycleChord(press) {
            model.cycleKind()
            return .handled
        }
        return .ignored
    }

    // MARK: - Route stage

    private var routeStage: some View {
        VStack(alignment: .leading, spacing: 0) {
            queryRow
                .padding(.top, 16)
            pickerList
        }
    }

    private var inlineSelectedChips: some View {
        let maxVisible = 3
        let overflow = max(0, model.selectedDestinations.count - maxVisible)
        let visible = Array(model.selectedDestinations.suffix(maxVisible))

        return HStack(spacing: 6) {
            if overflow > 0 {
                Text("+\(overflow)")
                    .font(theme.font(size: 12).weight(.semibold))
                    .foregroundStyle(theme.secondary)
                    .padding(.horizontal, 8)
                    .frame(height: 26)
                    .background(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .fill(theme.accent.opacity(0.14))
                    )
            }
            ForEach(visible) { dest in
                let chip = theme.chip(for: dest.kind)
                HStack(spacing: 5) {
                    Text(dest.title)
                        .font(theme.font(size: 13).weight(.medium))
                        .foregroundStyle(chip.text)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text("×")
                        .font(theme.font(size: 13).weight(.regular))
                        .foregroundStyle(chip.text)
                        .fixedSize()
                }
                .padding(.horizontal, 9)
                .frame(maxWidth: 120, minHeight: 26, maxHeight: 26)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(LinearGradient(
                            colors: [chip.fillTop, chip.fillBottom],
                            startPoint: .top, endPoint: .bottom
                        ))
                )
                .onTapGesture {
                    model.removeSelected(dest)
                }
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private var queryRow: some View {
        HStack(alignment: .center, spacing: 8) {
            if !model.selectedDestinations.isEmpty {
                inlineSelectedChips
            }
            TextField("", text: $model.query)
                .textFieldStyle(.plain)
                .font(theme.font(size: 22).weight(.light))
                .foregroundStyle(theme.foreground)
                .tint(theme.accent)
                .focused($focus, equals: .query)
                .frame(minWidth: 120, maxWidth: .infinity, alignment: .leading)
                .placeholder(model.queryPlaceholder,
                             when: model.query.isEmpty,
                             theme: theme, size: 22)
                .onKeyPress(.upArrow) {
                    model.moveSelection(-1)
                    return .handled
                }
                .onKeyPress(.downArrow) {
                    model.moveSelection(1)
                    return .handled
                }
                .onKeyPress(phases: .down) { press in
                    handleQueryKey(press)
                }
            if let badge = model.snippetKind.badgeLabel {
                kindBadge(badge)
                    .fixedSize()
            }
            Text(String(format: "%.1fms", model.lastFilterMS))
                .font(theme.font(size: 11))
                .foregroundStyle(theme.dim)
                .fixedSize()
        }
        .frame(height: 30)
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }

    private var pickerList: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Full bleed, no inset — Gyors' query/list separator.
            Divider().opacity(0.3)

            DestinationListView(
                ranked: model.ranked,
                selectionIndex: model.selectionIndex,
                selectedIDs: model.selectedIDs,
                theme: theme
            )

            hintRow
                .padding(.horizontal, 20)
                .padding(.top, 6)
                .padding(.bottom, 12)
        }
    }

    private func handleQueryKey(_ press: KeyPress) -> KeyPress.Result {
        if press.key == .return {
            model.submitRoute()
            return .handled
        }
        if press.key == .tab {
            model.toggleHighlightedSelection()
            return .handled
        }
        if isKindCycleChord(press) {
            model.cycleKind()
            return .handled
        }
        if isBackspace(press), model.popLastSelection() {
            return .handled
        }
        return .ignored
    }

    private func isKindCycleChord(_ press: KeyPress) -> Bool {
        press.modifiers.contains(.command)
            && press.characters.lowercased() == "t"
    }

    private func isBackspace(_ press: KeyPress) -> Bool {
        if press.key == .delete { return true }
        return press.characters == "\u{7F}" || press.characters == "\u{08}"
    }

    // MARK: - Shared bits

    private func kindBadge(_ label: String) -> some View {
        Text(label)
            .font(theme.font(size: 11).weight(.semibold))
            .foregroundStyle(model.snippetKind == .thread ? theme.accent : theme.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(theme.accent.opacity(model.snippetKind == .thread ? 0.16 : 0.08))
            )
    }

    private var hintRow: some View {
        Text(model.hintText)
            .font(theme.font(size: 11))
            .foregroundStyle(theme.dim)
    }
}

private extension View {
    /// Own the placeholder instead of using `TextField(prompt:)`. SwiftUI
    /// overrides the prompt's `foregroundColor` with its own control styling,
    /// so a themed prompt renders at the system placeholder tone regardless of
    /// what we pass — too dark on Ember (Charles, 2026-08-21).
    func placeholder(_ text: String, when visible: Bool, theme: Theme, size: CGFloat) -> some View {
        overlay(alignment: .topLeading) {
            if visible {
                Text(text)
                    .font(theme.font(size: size).weight(.light))
                    .foregroundStyle(theme.secondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .allowsHitTesting(false)
            }
        }
    }
}

private struct HeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}
