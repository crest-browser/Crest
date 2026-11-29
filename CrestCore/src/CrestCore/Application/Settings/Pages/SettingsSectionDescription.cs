using CrestCore.Contracts;

namespace CrestCore.Application;

/// One group of rows on a Settings page as the core describes it: its
/// section, its rows in order, the notes under it, of which a group reads the
/// first written for its platform, and when this device offers the group. A
/// group none of whose rows is offered is absent.
internal sealed class SettingsSectionDescription {
    #region Variables

    private readonly SettingsSection section;
    private readonly IReadOnlyList<SettingsRowDescription> rows;
    private readonly IReadOnlyList<SettingsFootnote> footnotes;
    private readonly Func<SettingsPageContext, SettingsText?>? footer;
    private readonly Func<SettingsPageContext, bool> offered;

    #endregion

    #region Constructors

    internal SettingsSectionDescription(SettingsSection section, IReadOnlyList<SettingsRowDescription> rows,
        IReadOnlyList<SettingsFootnote>? footnotes = null, Func<SettingsPageContext, bool>? offered = null,
        Func<SettingsPageContext, SettingsText?>? footer = null) {
        this.section = section;
        this.rows = rows;
        this.footnotes = footnotes ?? [];
        this.footer = footer;
        this.offered = offered ?? (_ => true);
    }

    #endregion

    #region Actions - Answering

    /// The group as `context` shows it, or null where it is not offered or
    /// none of its rows is.
    internal SettingsPageSection? Section(SettingsPageContext context) {
        if (!offered(context)) return null;
        IReadOnlyList<SettingsRow> shown = [.. rows.Select(row => row.Row(context)).OfType<SettingsRow>()];
        if (shown.Count == 0) return null;
        var resolvedFooter = footer?.Invoke(context)
            ?? (footnotes.FirstOrDefault(note => note.ReadsOn(context.Platform)) is { } footnote
                ? new SettingsFootnoteText(footnote)
                : null);
        return new SettingsPageSection(section, section.TitleText, resolvedFooter, shown);
    }

    #endregion
}
