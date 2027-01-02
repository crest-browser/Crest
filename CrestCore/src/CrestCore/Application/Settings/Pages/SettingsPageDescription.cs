using CrestCore.Contracts;

namespace CrestCore.Application;

/// A Settings page as the core describes it: its groups of rows, in order.
/// Each page is a class of its own that lists its groups; this answers any of
/// them alike, and names no page.
internal abstract class SettingsPageDescription {
    #region Variables

    private readonly IReadOnlyList<SettingsSectionDescription> sections;
    internal IReadOnlyList<Type> Refreshes { get; }

    #endregion

    #region Constructors

    protected SettingsPageDescription(IReadOnlyList<SettingsSectionDescription> sections, params Type[] refreshes) {
        this.sections = sections;
        Refreshes = refreshes;
    }

    #endregion

    #region Actions - Answering

    internal SettingsPageContentAnswer Content(SettingsText title, SettingsPageContext context) =>
        new(title, [.. sections.Select(section => section.Section(context)).OfType<SettingsPageSection>()], Routing(context),
            DevelopmentSites(context));

    protected virtual SettingsLinkRoutes? Routing(SettingsPageContext context) => null;

    protected virtual SettingsDevelopmentSites? DevelopmentSites(SettingsPageContext context) => null;

    /// Resolve against the live descriptions without constructing a second form on every edit.
    internal SettingsCommit? Offering(SettingsPageContext context, Intent edit) {
        foreach (var section in sections)
            if (section.Offering(context, edit) is { } change) return change;
        return null;
    }

    #endregion
}
