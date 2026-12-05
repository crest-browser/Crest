using CrestCore.Domain;

namespace CrestCore.Contracts;

/// The app-wide behavior preferences of one installation: what a window opens with,
/// page translation and its per-language rules, spelling, automatic Picture in
/// Picture and whether it floats a video playing without sound, what closing a pinned tab and closing a saved tab each do, whether
/// an unloaded saved tab stays as it is or offers to be deleted, whether Split
/// View focus follows the pointer, whether local pages open with the developer
/// toolbar, whether holding a Most Recent Tab shortcut shows the recent tabs,
/// where among the open tabs a new tab opens and whether one opened from a tab
/// in a folder opens in that folder instead, whether quitting from the
/// keyboard or the Quit menu item asks first, how the command palette ranks
/// and arranges what it offers, whether the sidebar offers Tidy or shows
/// Now Playing, how long a tab stays off screen before it sleeps, and the
/// sites whose tabs never sleep. Translation rules are in
/// ordinal order of their source language. They stay on this device and never
/// become sync records.
public sealed record AppPreferences(StartupBehavior Startup, bool OffersTranslation, bool AutomaticallyTranslates,
    IReadOnlyList<TranslationRule> TranslationRules, bool ChecksSpelling, bool AutomaticallyEntersPictureInPicture,
    SavedTabClosePolicy PinnedTabClose, SavedTabClosePolicy SavedTabClose, bool SavedTabFaviconReturnsToSavedUrl,
    bool UnloadedSavedTabsStay, bool SplitFocusFollowsMouse, bool AutomaticallyShowsDeveloperToolbar, bool ShowsRecentTabs,
    NewTabPosition NewTabPosition, bool NewTabsJoinFolder, bool ConfirmsQuit,
    PalettePreferences Palette, bool FloatsVideoOnAppSwitch, bool FloatsVideoOnDesktopSwitch,
    bool RedocksVideoOnFocus, TabSleepPolicy TabSleep, IReadOnlyList<string> AwakeSites, bool OffersTabTidying = false, bool FloatsMutedVideo = false, bool HidesNowPlaying = false) {
    #region Static Variables

    /// The documented defaults for a person who never chose, which a platform
    /// shows and applies until its session holds the record.
    public static AppPreferences Default { get; } = new(StartupBehavior.ShowStartPage, OffersTranslation: true,
        AutomaticallyTranslates: false, TranslationRules: [], ChecksSpelling: false, AutomaticallyEntersPictureInPicture: true,
        PinnedTabClose: SavedTabClosePolicy.ResumeLastLocation, SavedTabClose: SavedTabClosePolicy.ResumeLastLocation,
        SavedTabFaviconReturnsToSavedUrl: false, UnloadedSavedTabsStay: true,
        SplitFocusFollowsMouse: false,
        AutomaticallyShowsDeveloperToolbar: true, ShowsRecentTabs: true, NewTabPosition.Top, NewTabsJoinFolder: false,
        ConfirmsQuit: false, PalettePreferences.Default, FloatsVideoOnAppSwitch: false, FloatsVideoOnDesktopSwitch: false,
        RedocksVideoOnFocus: true, TabSleepPolicy.Never, AwakeSites: [], OffersTabTidying: false, FloatsMutedVideo: false);

    #endregion

    #region Variables

    /// Collections are owned when constructed or replaced on a copy.
    public IReadOnlyList<TranslationRule> TranslationRules {
        get;
        init => field = [.. value];
    } = [.. TranslationRules];

    /// The hosts whose tabs never sleep, each lowercased once, in the order
    /// they were added. A host keeps its subdomains awake too.
    public IReadOnlyList<string> AwakeSites {
        get;
        init => field = [.. value];
    } = [.. AwakeSites];

    #endregion

    #region Actions - Translation

    /// Records a source language's translation choice through the rule set's
    /// alias rules.
    internal AppPreferences WithTranslationRule(string source, string target, bool isEnabled) =>
        this with { TranslationRules = AutomaticTranslationRules.Restore(TranslationRules).Set(source, target, isEnabled).Rules };

    #endregion

    #region Actions - Sleeping tabs

    /// The site a person typed or a page's address names, as `AwakeSites`
    /// keeps it: its host, lowercased, without a leading `www.`, or null when
    /// the text names no host.
    internal static string? AwakeSite(string text) {
        var trimmed = text.Trim();
        if (trimmed.Length == 0) return null;
        var spelling = trimmed.Contains("://", StringComparison.Ordinal) ? trimmed : "https://" + trimmed;
        if (!Uri.TryCreate(spelling, UriKind.Absolute, out var address) || address.HostNameType != UriHostNameType.Dns
            && address.HostNameType != UriHostNameType.IPv4 && address.HostNameType != UriHostNameType.IPv6) return null;
        var host = address.IdnHost.ToLowerInvariant();
        if (host.StartsWith("www.", StringComparison.Ordinal)) host = host[4..];
        return host.Length is > 0 and <= SiteOrigin.MaximumDnsHostLength ? host : null;
    }

    /// Whether a tab showing `url` stays awake: its host is one of the
    /// `AwakeSites` or a subdomain of one.
    internal bool KeepsAwake(string? url) {
        if (AwakeSites.Count == 0 || url is null || !Uri.TryCreate(url, UriKind.Absolute, out var address)) return false;
        var host = address.IdnHost.ToLowerInvariant();
        return AwakeSites.Any(site => host == site || host.EndsWith("." + site, StringComparison.Ordinal));
    }

    /// Adds `site` to the `AwakeSites` or takes it out. A site already there
    /// is not added twice.
    internal AppPreferences KeepingAwake(string site, bool keepsAwake) => this with {
        AwakeSites = keepsAwake
            ? AwakeSites.Contains(site) ? AwakeSites : [.. AwakeSites, site]
            : [.. AwakeSites.Where(awake => awake != site)]
    };

    #endregion

    #region Actions - Equality

    public bool Equals(AppPreferences? other) => other is not null
        && Startup == other.Startup
        && OffersTranslation == other.OffersTranslation
        && AutomaticallyTranslates == other.AutomaticallyTranslates
        && TranslationRules.SequenceEqual(other.TranslationRules)
        && ChecksSpelling == other.ChecksSpelling
        && AutomaticallyEntersPictureInPicture == other.AutomaticallyEntersPictureInPicture
        && PinnedTabClose == other.PinnedTabClose
        && SavedTabClose == other.SavedTabClose
        && SavedTabFaviconReturnsToSavedUrl == other.SavedTabFaviconReturnsToSavedUrl
        && UnloadedSavedTabsStay == other.UnloadedSavedTabsStay
        && SplitFocusFollowsMouse == other.SplitFocusFollowsMouse
        && AutomaticallyShowsDeveloperToolbar == other.AutomaticallyShowsDeveloperToolbar
        && ShowsRecentTabs == other.ShowsRecentTabs
        && NewTabPosition == other.NewTabPosition
        && NewTabsJoinFolder == other.NewTabsJoinFolder
        && ConfirmsQuit == other.ConfirmsQuit
        && Palette.Equals(other.Palette)
        && FloatsVideoOnAppSwitch == other.FloatsVideoOnAppSwitch
        && FloatsVideoOnDesktopSwitch == other.FloatsVideoOnDesktopSwitch
        && RedocksVideoOnFocus == other.RedocksVideoOnFocus
        && TabSleep == other.TabSleep
        && AwakeSites.SequenceEqual(other.AwakeSites)
        && OffersTabTidying == other.OffersTabTidying
        && FloatsMutedVideo == other.FloatsMutedVideo
        && HidesNowPlaying == other.HidesNowPlaying;

    public override int GetHashCode() => HashCode.Combine(Startup, OffersTranslation, AutomaticallyTranslates,
        TranslationRules.Count, ChecksSpelling, AutomaticallyEntersPictureInPicture,
        HashCode.Combine(PinnedTabClose, SavedTabClose, OffersTabTidying, AwakeSites.Count),
        HashCode.Combine(SavedTabFaviconReturnsToSavedUrl, UnloadedSavedTabsStay, SplitFocusFollowsMouse,
            AutomaticallyShowsDeveloperToolbar, ShowsRecentTabs, NewTabPosition, NewTabsJoinFolder,
            HashCode.Combine(ConfirmsQuit, Palette, FloatsVideoOnAppSwitch, FloatsVideoOnDesktopSwitch,
                RedocksVideoOnFocus, FloatsMutedVideo, HidesNowPlaying, TabSleep)));

    #endregion
}
