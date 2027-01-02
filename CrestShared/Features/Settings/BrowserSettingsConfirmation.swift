import SwiftUI

/// A question keeps the action that produced it, even if the selection changes.
struct BrowserSettingsConfirmation {
    let change: SettingsConfirmedCommit
    let accept: @MainActor () -> Void
}

extension BrowserSettingsConfirmation {
    init?(
        _ change: SettingsConfirmedCommit?,
        clearing perform: @escaping @MainActor (ClearSpaceBrowsingData) async -> Void
    ) {
        guard let change, let request = change.intent as? ClearSpaceBrowsingData else { return nil }
        self.init(change: change) { Task { await perform(request) } }
    }
}

extension View {
    func browserSettingsConfirmation(
        _ question: Binding<BrowserSettingsConfirmation?>, titleVisibility: Visibility = .automatic
    ) -> some View {
        confirmationDialog(
            question.wrappedValue?.change.title ?? "",
            isPresented: Binding(
                get: { question.wrappedValue != nil }, set: { if !$0 { question.wrappedValue = nil } }),
            titleVisibility: titleVisibility, presenting: question.wrappedValue
        ) { request in
            let change = request.change
            Button(change.confirmTitle, role: change.isDestructive ? .destructive : nil) {
                question.wrappedValue = nil
                request.accept()
            }
            Button("Cancel", role: .cancel) {}
        } message: { request in
            Text(request.change.message)
        }
    }
}
