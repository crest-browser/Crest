import Foundation

struct BrowserContentBlockingUpdate {
    let state: BrowserContentBlockingSessionState
    let previousState: BrowserContentBlockingSessionState?

    func policy(for spaceID: UUID) -> ContentBlockingPolicy {
        state.spaceIDs.contains(spaceID) ? state.policy : .off
    }

    func activation(for spaceID: UUID, isPresented: Bool) -> BrowserContentRuleListActivation {
        guard isPresented, let previousState, previousState.policy != state.policy,
            previousState.spaceIDs.contains(spaceID), state.spaceIDs.contains(spaceID)
        else { return .onNextNavigation }
        return .immediately
    }
}
