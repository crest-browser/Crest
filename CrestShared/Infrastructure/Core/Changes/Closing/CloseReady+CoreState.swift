import Foundation

extension CloseReady: RequestAnswer {
    /// A close preparation's end and its question about downloads in progress
    /// change no model: `CrestCore.prepareToClose` hears the end, and the
    /// question's presenter follows prompts.
    @MainActor func apply(to state: CoreState) {}
}

extension ClosePageAsked {
    /// A close that starts waiting on a page's question changes no model:
    /// the Apple apps present that question from the prompt itself. It sits
    /// beside the preparation's end, so the Xcode project needs no new file.
    @MainActor func apply(to state: CoreState) {}
}
