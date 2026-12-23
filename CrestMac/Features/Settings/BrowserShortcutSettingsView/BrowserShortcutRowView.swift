import SwiftUI

/// A shortcut's row: what it does, the keys it had while they are not its
/// default ones, the button that holds and takes its keys, and its menu. A
/// row of the system's keys shows a lock in place of its controls.
///
/// Everything keeps its place whatever the row shows, and a question about the
/// keys is asked over the row, as tall as it.
struct BrowserShortcutRowView: View, @MainActor Equatable {
    // MARK: - Variables

    let row: BrowserShortcutRow
    /// What the row waits for keys for, or nil while it does not.
    let recording: BrowserShortcutRecording?
    let question: BrowserShortcutQuestion?
    let model: BrowserShortcutSettingsModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var title: String { String(localized: row.title) }

    // MARK: - Actions - Identity

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.row == rhs.row && lhs.question?.id == rhs.question?.id
            && lhs.recording?.subject.title == rhs.recording?.subject.title
    }

    // MARK: - Actions - Drawing

    var body: some View {
        HStack(spacing: CrestSpacing.medium) {
            Image(systemName: row.symbol)
                .foregroundStyle(.secondary)
                .frame(width: BrowserShortcutSettingsMetrics.symbolWidth)
                .accessibilityHidden(true)
            ZStack {
                content
                    .opacity(question == nil ? 1 : 0)
                    .allowsHitTesting(question == nil)
                    .accessibilityHidden(question != nil)
                if let question {
                    BrowserShortcutQuestionView(title: title, question: question, model: model)
                        .transition(.opacity)
                }
            }
            .animation(CrestMotion.surface.unlessReducingMotion(reduceMotion), value: question?.id)
        }
        .padding(.horizontal, CrestSpacing.medium)
        .frame(height: BrowserShortcutSettingsMetrics.rowHeight)
        .accessibilityElement(children: .contain)
    }

    private var content: some View {
        HStack(spacing: CrestSpacing.small) {
            BrowserShortcutRowTitle(row: row)
            if row.subject == nil {
                kept
            } else {
                defaultKeys
                BrowserShortcutKeyButton(row: row, title: title, recording: recording, model: model)
                moreButton
            }
        }
    }

    /// The system's keys, where another row has its button, and a lock.
    @ViewBuilder
    private var kept: some View {
        Group {
            if row.caps.isEmpty {
                Text(BrowserShortcutSettingsPresentation.noKeys)
                    .foregroundStyle(.secondary)
            } else {
                CrestKeyCaps(caps: row.caps)
            }
        }
        .frame(width: BrowserShortcutSettingsMetrics.keysSize.width)
        Image(systemName: "lock.fill")
            .foregroundStyle(.secondary)
            .frame(width: CrestLayout.pointerHitTarget)
            .help("The system keeps these keys")
            .accessibilityLabel(Text("The system keeps these keys"))
    }

    /// The default keys of a row that has others, and the arrow that puts them
    /// back, which keep their room while the row has nothing to put back.
    private var defaultKeys: some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            HStack(spacing: CrestSpacing.extraSmall) {
                Text("Was")
                if row.defaultCaps.isEmpty {
                    Text(BrowserShortcutSettingsPresentation.noKeys)
                } else {
                    CrestKeyCaps(caps: row.defaultCaps, size: .compact)
                }
            }
            .font(CrestTypography.metadata)
            .foregroundStyle(.secondary)
            .fixedSize()
            .opacity(row.showsDefault ? 1 : 0)
            .accessibilityHidden(!row.showsDefault)

            Button {
                model.reset(row)
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .font(CrestTypography.badge)
            }
            .buttonStyle(
                CrestChromeButtonStyle.circle(
                    diameter: BrowserShortcutSettingsMetrics.resetDiameter, showsRestingFill: true,
                    hitOutset: BrowserShortcutSettingsMetrics.resetOutset)
            )
            .opacity(row.isCustomized ? 1 : 0)
            .allowsHitTesting(row.isCustomized)
            .disabled(!row.isCustomized)
            .accessibilityHidden(!row.isCustomized)
            .accessibilityLabel(Text("Reset \(title) to default"))
            .help(Text("Reset \(title) to default"))
        }
        .animation(CrestMotion.surface.unlessReducingMotion(reduceMotion), value: row.isCustomized)
    }

    private var moreButton: some View {
        Button {
            BrowserShortcutRowMenu(row: row, model: model).present()
        } label: {
            Image(systemName: "ellipsis")
        }
        .buttonStyle(
            CrestChromeButtonStyle(
                controlSize: CGSize(width: CrestLayout.pointerHitTarget, height: CrestLayout.pointerHitTarget))
        )
        .help(Text(BrowserShortcutSettingsPresentation.shortcutActions))
        .accessibilityLabel(Text(BrowserShortcutSettingsPresentation.actionsAccessibilityLabel(title: title)))
    }
}

/// What a row does, over why a search found it, what else does the same, or
/// who has its keys now.
private struct BrowserShortcutRowTitle: View {
    // MARK: - Variables

    let row: BrowserShortcutRow

    private var detail: String? {
        if let word = row.foundBy { return String(localized: "Also found as “\(word)”") }
        if let command = row.takenBy { return String(localized: "Used by \(command.title())") }
        return nil
    }

    // MARK: - Actions - Drawing

    var body: some View {
        VStack(alignment: .leading, spacing: CrestFormRowMetrics.titleSpacing) {
            Text(row.title)
                .lineLimit(1)
                .help(Text(row.title))
            if detail != nil || row.keepsRoomForAlternates {
                HStack(spacing: CrestSpacing.small) {
                    if let detail {
                        Text(verbatim: detail)
                            .lineLimit(1)
                    }
                    if row.keepsRoomForAlternates { alternates }
                }
                .font(CrestTypography.metadata)
                .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var alternates: some View {
        HStack(spacing: CrestSpacing.extraSmall) {
            Text("Also")
            ForEach(row.alternates.indices, id: \.self) { index in
                CrestKeyCaps(caps: row.alternates[index], size: .compact)
            }
        }
        .frame(height: CrestKeyCapSize.compact.side)
        .opacity(row.alternates.isEmpty ? 0 : 1)
        .accessibilityHidden(row.alternates.isEmpty)
    }
}

/// The one button that is a row's keys: pressing it waits for new ones in its
/// place.
private struct BrowserShortcutKeyButton: View {
    // MARK: - Variables

    let row: BrowserShortcutRow
    let title: String
    let recording: BrowserShortcutRecording?
    let model: BrowserShortcutSettingsModel

    private var isRecording: Bool { recording != nil }

    // MARK: - Actions - Drawing

    var body: some View {
        Button {
            model.toggleRecording(row)
        } label: {
            ZStack {
                keys
                    .opacity(isRecording ? 0 : 1)
                Text(prompt)
                    .minimumScaleFactor(BrowserShortcutSettingsMetrics.promptScale)
                    .padding(.horizontal, CrestSpacing.extraSmall)
                    .opacity(isRecording ? 1 : 0)
            }
            .font(CrestTypography.controlTitle)
            .lineLimit(1)
        }
        .buttonStyle(
            CrestChromeButtonStyle(
                controlSize: BrowserShortcutSettingsMetrics.keysSize,
                showsRestingFill: row.caps.isEmpty && !isRecording, isSelected: isRecording,
                tint: isRecording ? CrestBrandTheme.accentText : nil)
        )
        .background {
            if isRecording {
                BrowserShortcutKeyCatcher(
                    receive: model.record, clear: model.clearRecorded, end: { model.endRecording(in: row.id) })
            }
        }
        .help(Text(BrowserShortcutSettingsPresentation.recorderHelp))
        .accessibilityLabel(Text(BrowserShortcutSettingsPresentation.recorderAccessibilityLabel(title: title)))
        .accessibilityValue(Text(verbatim: spokenValue))
        .accessibilityHint(Text(BrowserShortcutSettingsPresentation.recorderHelp))
        .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.recorderPrefix + row.id)
    }

    @ViewBuilder
    private var keys: some View {
        if !row.caps.isEmpty {
            CrestKeyCaps(caps: row.caps)
        } else if row.differs {
            Text(BrowserShortcutSettingsPresentation.numbersDiffer)
        } else {
            Label("Add Keys", systemImage: "plus")
        }
    }

    /// What the button waits for: the row's keys, or those of the one number
    /// the person is changing.
    private var prompt: String {
        guard let subject = recording?.subject else { return "" }
        let isWholeRow = subject.title == row.title
        return isWholeRow
            ? String(localized: subject.keysPrompt) : String(localized: "Keys for \(String(localized: subject.title))")
    }

    private var spokenValue: String {
        if isRecording { return prompt }
        if !row.caps.isEmpty { return row.caps.spokenDescription() }
        return String(
            localized: row.differs
                ? BrowserShortcutSettingsPresentation.numbersDiffer : BrowserShortcutSettingsPresentation.unassigned)
    }
}

/// Asks, over a row, what the person wants to do about the keys they pressed.
private struct BrowserShortcutQuestionView: View {
    // MARK: - Variables

    let title: String
    let question: BrowserShortcutQuestion
    let model: BrowserShortcutSettingsModel

    // MARK: - Actions - Drawing

    var body: some View {
        HStack(spacing: CrestSpacing.small) {
            VStack(alignment: .leading, spacing: CrestFormRowMetrics.titleSpacing) {
                Text(verbatim: title)
                    .lineLimit(1)
                HStack(spacing: CrestSpacing.extraSmall) {
                    CrestKeyCaps(caps: question.caps, size: .compact)
                    Text(verbatim: question.message)
                        .font(CrestTypography.metadata)
                        .foregroundStyle(CrestColor.warning)
                        .lineLimit(1)
                        .help(Text(verbatim: question.message))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(BrowserShortcutSettingsAccessibilityID.question)

            Button(BrowserShortcutSettingsPresentation.cancel, role: .cancel, action: model.cancelQuestion)
                .keyboardShortcut(.cancelAction)
            Button(String(localized: question.answer.title), action: model.answerQuestion)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
