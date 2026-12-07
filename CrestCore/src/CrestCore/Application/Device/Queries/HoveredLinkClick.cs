using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// What clicking a hovered link opens, or null when the preview names nothing.
public sealed record HoveredLinkClickAnswer(LinkClickOutcome? Outcome);

#endregion

/// What clicking a hovered link opens while `Modifiers` are held. A
/// Control-click has no outcome, because it opens the link's menu.
public sealed record HoveredLinkClick(Guid PageId, string Url, bool TopLevel, ShortcutModifiers Modifiers)
    : Query<HoveredLinkClickAnswer> {
    #region Actions - Answering

    internal override HoveredLinkClickAnswer Answer(CrestApp app) {
        if (Modifiers == ShortcutModifiers.None || Modifiers.HasFlag(ShortcutModifiers.Control)) return new(Outcome: null);
        var gesture = new LinkGesture(UserActivated: true, TopLevel, Modifiers, MiddleClick: false);
        // Verified, so the hint names the Space route that a real Chromium click takes.
        var decision = app.Device.Answer(new LinkNavigation(PageId, Url, gesture, VerifiedLinkClick: true), app.Pages).Decision;
        return new(decision.Outcome ?? EngineOutcome(app));
    }

    /// What the page's engine opens for a click the core leaves to it. With
    /// Command held, Shift only chooses how a tab opens.
    private LinkClickOutcome? EngineOutcome(CrestApp app) =>
        Modifiers.HasFlag(ShortcutModifiers.Shift) && !Modifiers.HasFlag(ShortcutModifiers.Command)
            && new WebAddress(Url).Origin is not null
            ? app.Pages.Hosted(PageId)?.Engine.Kind.ShiftClickOutcome
            : null;

    #endregion
}
