using CrestCore.Contracts;

namespace CrestCore.Application;

/// One group of a Settings page the platform still draws itself, as far as
/// search needs it: the group and the rows it holds, and the devices whose
/// page draws it. The core lists the group wherever its page is offered; the
/// platform that draws the page decides whether it shows the group just now,
/// as Agents shows Connected only while an agent is connected.
internal sealed class SettingsSectionOutline {
    #region Variables

    /// The group search opens.
    internal SettingsSection Section { get; }
    private readonly IReadOnlyList<SettingsItem> items;
    private readonly Func<DevicePlatform, bool> drawnOn;

    #endregion

    #region Constructors

    internal SettingsSectionOutline(SettingsSection section, IReadOnlyList<SettingsItem>? items = null,
        Func<DevicePlatform, bool>? drawnOn = null) {
        Section = section;
        this.items = items ?? [];
        this.drawnOn = drawnOn ?? (_ => true);
    }

    #endregion

    #region Actions - Search

    /// The words that find the group: its heading, its search words and its
    /// rows' titles, in English.
    internal IEnumerable<string?> SearchWords() => [Section.Title, Section.SearchTerms, .. items.Select(item => item.Title)];

    /// What Settings search finds the group by on `platform`, opening it in
    /// `page`, whose title names a group with neither a heading nor rows; or
    /// null where `platform` does not draw it.
    internal SettingsSearchEntry? SearchEntry(DevicePlatform platform, SettingsSearchTarget target, SettingsText page) {
        if (!drawnOn(platform)) return null;
        IEnumerable<SettingsText?> terms = [Section.SearchTermsText, .. items.Select(item => item.TitleText)];
        return new SettingsSearchEntry(target, Section.TitleText ?? items.FirstOrDefault()?.TitleText ?? page,
            [.. terms.OfType<SettingsText>()]);
    }

    #endregion
}
