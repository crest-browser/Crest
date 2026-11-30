import SwiftUI

/// Builds a settings page out of ``BrowserSettingsSectionSlot``s,
/// ``BrowserSettingsSectionList``s, views whose body is one of those,
/// ``BrowserSettingsDisclosureRegion``s and ``BrowserSettingsPaneNote``s, with
/// `if`, `if let`, `switch` and `#if` around them.
@MainActor @resultBuilder
enum BrowserSettingsSectionsBuilder {
    static func buildExpression<Header: View, Content: View>(
        _ region: BrowserSettingsDisclosureRegion<Header, Content>
    ) -> BrowserSettingsDisclosureRegion<Header, Content> {
        region
    }

    static func buildExpression<Content: View>(
        _ slot: BrowserSettingsSectionSlot<Content>
    ) -> BrowserSettingsSectionSlot<Content> {
        slot
    }

    static func buildExpression<Content: View>(
        _ list: BrowserSettingsSectionList<Content>
    ) -> BrowserSettingsSectionList<Content> {
        list
    }

    static func buildExpression<Content: View>(
        _ note: BrowserSettingsPaneNote<Content>
    ) -> BrowserSettingsPaneNote<Content> {
        note
    }

    /// A section view of its own whose body is a slot.
    static func buildExpression<Sections: View, Content: View>(
        _ sections: Sections
    ) -> Sections where Sections.Body == BrowserSettingsSectionSlot<Content> {
        sections
    }

    /// A view of its own that draws a run of sections.
    static func buildExpression<Sections: View, Content: View>(
        _ sections: Sections
    ) -> Sections where Sections.Body == BrowserSettingsSectionList<Content> {
        sections
    }

    static func buildBlock() -> EmptyView {
        EmptyView()
    }

    static func buildPartialBlock<Content: View>(first: Content) -> Content {
        first
    }

    static func buildPartialBlock<Earlier: View, Next: View>(
        accumulated: Earlier, next: Next
    ) -> BrowserSettingsSectionRun<Earlier, Next> {
        BrowserSettingsSectionRun(earlier: accumulated, next: next)
    }

    static func buildOptional<Content: View>(_ content: Content?) -> Content? {
        content
    }

    static func buildEither<First: View, Second: View>(
        first: First
    ) -> BrowserSettingsSectionChoice<First, Second> {
        .first(first)
    }

    static func buildEither<First: View, Second: View>(
        second: Second
    ) -> BrowserSettingsSectionChoice<First, Second> {
        .second(second)
    }
}

/// Sections one after another, as a page's builder strings them together.
struct BrowserSettingsSectionRun<Earlier: View, Next: View>: View {
    let earlier: Earlier
    let next: Next

    var body: some View {
        earlier
        next
    }
}

/// One of two runs of sections, for an `if`–`else` or `switch` in a page.
enum BrowserSettingsSectionChoice<First: View, Second: View>: View {
    case first(First)
    case second(Second)

    var body: some View {
        switch self {
        case .first(let content): content
        case .second(let content): content
        }
    }
}
