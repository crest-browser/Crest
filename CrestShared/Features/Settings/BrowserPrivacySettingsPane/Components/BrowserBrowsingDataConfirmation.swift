import SwiftUI

extension View {
    /// Keep the original request with its question so a later selection can never replace the approved target.
    func browserBrowsingDataConfirmation(
        _ question: Binding<SettingsConfirmedCommit?>,
        perform: @escaping @MainActor (ClearSpaceBrowsingData) async -> Void
    ) -> some View {
        confirmationDialog(
            question.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { question.wrappedValue != nil }, set: { if !$0 { question.wrappedValue = nil } }),
            titleVisibility: .visible, presenting: question.wrappedValue
        ) { change in
            Button(change.confirmTitle, role: change.isDestructive ? .destructive : nil) {
                guard let request = change.intent as? ClearSpaceBrowsingData else { return }
                Task { await perform(request) }
            }
            Button("Cancel", role: .cancel) {}
        } message: { change in
            Text(change.message)
        }
    }
}
