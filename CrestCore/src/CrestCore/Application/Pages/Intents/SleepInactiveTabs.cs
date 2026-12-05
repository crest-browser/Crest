using CrestCore.Application;

namespace CrestCore.Contracts;

/// The shell's regular check for tabs that have stayed off screen past the
/// app's `TabSleepPolicy`. The core puts each of them to sleep as memory
/// pressure would unload it, and keeps the same pages awake: one a window
/// shows, one running media, one whose tab keeps its page loaded or an agent
/// uses, one showing a site the person keeps awake, and a Quick Window's or
/// Peek's page. Nothing sleeps while the policy is Never or on a platform
/// that does not sleep tabs.
public sealed record SleepInactiveTabs : PageIntent {
    #region Actions - Pages

    internal override void Apply(Pages pages, PageTurn turn) {
        if (!pages.Device.Platform.Tabs.SleepsInactiveTabs) return;
        var now = pages.Clock.Now;
        pages.Stamp(now, turn.Issue);
        foreach (var page in pages.Unloadable().Where(page => Sleeps(pages.Preferences(page), page, now)).ToArray())
            pages.Unload(page, turn);
    }

    #endregion

    #region Actions - Sleeping

    private static bool Sleeps(AppPreferences preferences, Page page, DateTimeOffset now) =>
        preferences.TabSleep.Sleeps(page.HiddenSince!.Value, now) && !preferences.KeepsAwake(page.Live.Url);

    #endregion
}
