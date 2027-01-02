using CrestCore.Application;

namespace CrestCore.Contracts;

/// The Settings destinations and per-Space tabs this device offers now, in
/// display order: the leading sidebar list, the trailing sidebar list after
/// Spaces, every offered destination (including Space-hosted and child
/// destinations), and the per-Space tabs.
public sealed record SettingsCatalogAnswer(
    IReadOnlyList<SettingsSidebarPage> Leading,
    IReadOnlyList<SettingsWindowRow> OverWindow,
    IReadOnlyList<SettingsSidebarPage> Trailing,
    IReadOnlyList<SettingsDestination> Offered,
    IReadOnlyList<SettingsSpaceTab> SpaceTabs,
    SettingsDestination Home, SettingsSpaceTab SpaceHome, IReadOnlyList<SettingsPath> Paths);

/// A deep link on this device. A subject held by a Space opens its tab.
/// A nested page selects its parent's row. An unavailable page returns home.
public sealed record SettingsPath(SettingsDestination Requested, SettingsDestination Page,
    SettingsDestination Sidebar, SettingsSpaceTab? SpaceTab);

/// A sidebar page and all the offered pages whose localized words find it.
public sealed record SettingsSidebarPage(SettingsDestination Destination, IReadOnlyList<SettingsDestination> SearchIn);

/// A Settings row that runs a window command. The host can also match the
/// words of the associated Settings destination in its own language.
public sealed record SettingsWindowRow(string Identifier, BrowserCommand Command, string Symbol, SettingsText Title,
    SettingsText Help, SettingsDestination? Destination);

#region Pages

/// A Settings page as this device offers it now: its title and its groups of
/// rows, in order. A row or group whose feature this device or its engines do
/// not offer is absent rather than disabled. `DevelopmentSites` are the sites
/// the person names as development work and the workspace that keeps them,
/// on the page that lists them.
public sealed record SettingsPageContentAnswer(SettingsText Title, IReadOnlyList<SettingsPageSection> Sections,
    SettingsLinkRoutes? Routing = null, SettingsDevelopmentSites? DevelopmentSites = null);

/// The development sites a page lists, in order, and the workspace an edit of them names.
public sealed record SettingsDevelopmentSites(Guid WorkspaceId, IReadOnlyList<string> Hosts);

/// Only the names and IDs needed for the picker. Routes stay private while
/// any destination is locked.
public sealed record SettingsLinkRoutes(IReadOnlyList<LinkRoute> Routes, IReadOnlyList<SettingsRouteSpace> Spaces, Guid SelectedSpaceId);

public sealed record SettingsRouteSpace(Guid Id, string Name);

/// One group of rows on a page: its heading and the note under it, where it
/// has them, its rows in order, and what the group's one Reset commits:
/// present only on a group that puts its rows back together, as the Mac's
/// `CrestSettingsGroup` does, and only while at least one of them has moved
/// off its default.
public sealed record SettingsPageSection(SettingsSection Section, SettingsText? Title, SettingsText? Footer,
    IReadOnlyList<SettingsRow> Rows, SettingsCommit? Reset);

/// One row of a page: what it is, its title and the line under it, whether
/// the person can change it now, how the row is drawn, the control that shows
/// and changes its value, the quiet note beside that control where it has one,
/// and what putting the row back as it ships commits, present only while the
/// row has moved off its default, as the Mac's `CrestSettingRow` shows its
/// reset.
public sealed record SettingsRow(SettingsItem Item, SettingsText Title, SettingsText? Subtitle, bool IsEnabled,
    SettingsRowStyle Style, SettingsControl Control, SettingsRowNote? Note, SettingsCommit? Reset);

/// The quiet note beside a row's control, such as "Customized": its words,
/// whether they are true now, and whether the row keeps their room while they
/// are not, so its control never moves. A row that keeps no room has no note
/// while the words are not true.
public sealed record SettingsRowNote(SettingsText Text, bool Applies, bool KeepsRoom);

#endregion

#region Controls

/// How a row shows its value and lets the person change it. Each platform
/// draws every case through its visitor, so a case added here fails to
/// compile until each platform draws it.
[ContractUnion(HasVisitor = true)]
public abstract record SettingsControl {
    internal virtual SettingsCommit? Offering(SettingsPageContext context, Intent edit) => null;
}

/// A switch that is on or off, and what turning it the other way commits.
public sealed record SettingsSwitchControl(bool IsOn, SettingsCommit Toggle) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Toggle.Offers(edit) ? Toggle : null;
}

/// A choice from a menu of options, in order, one of which may be selected.
public sealed record SettingsMenuControl(IReadOnlyList<SettingsOption> Options) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Options.FirstOrDefault(option => option.Select.Offers(edit))?.Select;
}

/// A row the platform draws by hand.
public sealed record SettingsSurfaceControl(SettingsSurface Surface) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Surface.Offering(context, edit);
}

/// A number chosen with a slider: its value now, between `Minimum` and
/// `Maximum`, moving in `Step` from `Minimum` or freely where `Step` is null,
/// and the `Readout` for the value now; the row's reset puts its standard
/// back.
/// `Readouts` holds the readout of every value from `Minimum` to `Maximum` in
/// increments of `ReadoutInterval`, so a platform shows the readout of a value
/// the person is still dragging by the entry nearest it, half an interval
/// rounding up, without asking the core or writing text. Picking a value sends
/// `SetSettingsNumber` with `Target` as it came and the number picked, which
/// the core holds to the range and step.
public sealed record SettingsNumberControl(double Value, double Minimum, double Maximum, double? Step,
    SettingsText Readout, double ReadoutInterval, IReadOnlyList<SettingsText> Readouts, SettingsNumberTarget Target) : SettingsControl;

/// A button that does something: its `Title`, the SF Symbol drawn beside it
/// where it has one, whether it is drawn as destructive, what pressing it
/// commits, and whether it stands at the row's end, as Appearance's Reset
/// All does, rather than at its start.
public sealed record SettingsActionControl(SettingsText Title, string? Symbol, bool IsDestructive, SettingsCommit Action,
    bool StandsAtEnd) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Action.Offers(edit) ? Action : null;
}

/// A row that opens another Settings page, `Destination`, as Settings opens
/// any destination, with the SF Symbol drawn beside its title where it has
/// one.
public sealed record SettingsDestinationControl(SettingsDestination Destination, string? Symbol) : SettingsControl;

/// A row that leaves Settings for a page on the web: the whole row is pressed,
/// and an arrow at its end says it leaves, as About's community and support
/// rows are. `Open` is what pressing it commits.
public sealed record SettingsLinkControl(SettingsCommit Open) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Open.Offers(edit) ? Open : null;
}

/// One option of a menu: its title, the icon drawn beside it where it has
/// one, whether it is the one chosen now, what choosing it commits, and, for
/// one that names a search provider, that provider, whose own icon a platform
/// that keeps those icons draws beside the title.
public sealed record SettingsOption(SettingsText Title, MenuIcon? Icon, bool IsSelected, SettingsCommit Select,
    SearchProvider? Provider = null);

/// A choice among a few options shown side by side, one of which may be
/// selected, as a segmented control shows them; choosing one commits what
/// it says.
public sealed record SettingsSegmentedControl(IReadOnlyList<SettingsOption> Options) : SettingsControl {
    internal override SettingsCommit? Offering(SettingsPageContext context, Intent edit) =>
        Options.FirstOrDefault(option => option.Select.Offers(edit))?.Select;
}

/// One row for each of the window's Spaces, in order, each of which opens
/// that Space's own tab in Settings, as the Mac's Privacy page leads to each
/// Space's Privacy. A page cannot list one row per Space, since a row is
/// known by its item alone, so the Spaces travel together.
public sealed record SettingsSpaceLinksControl(IReadOnlyList<SettingsSpaceLink> Links) : SettingsControl;

/// One Space a `SettingsSpaceLinksControl` lists: the Space, its name and
/// crest, the tab of its page pressing it opens, and the accessibility
/// identifier the Mac's row for it ships with.
public sealed record SettingsSpaceLink(Guid SpaceId, SettingsText Name, MenuIcon Crest, SettingsSpaceTab Tab,
    string AccessibilityIdentifier);

#endregion

#region Commits

/// What changing a row does: the core intent the platform sends back as it
/// is, at once or once the person confirms, or several such commits in
/// order, as a group's Reset makes them. The platform performs every case
/// through its performer, so a case added here fails to compile until each
/// platform performs it.
[ContractUnion(HasPerformer = true)]
public abstract record SettingsCommit {
    internal virtual bool Offers(Intent edit) => false;
}

/// Sends `Intent` at once.
public sealed record SettingsImmediateCommit(Intent Intent) : SettingsCommit {
    internal override bool Offers(Intent edit) => Intent == edit;
}

/// Asks first, in a dialog with `Title`, `Message` and a confirm button
/// titled `ConfirmTitle`, drawn as destructive when `IsDestructive`, and sends
/// `Intent` once the person confirms.
public sealed record SettingsConfirmedCommit(SettingsText Title, SettingsText Message, SettingsText ConfirmTitle, bool IsDestructive,
    Intent Intent) : SettingsCommit {
    internal override bool Offers(Intent edit) => Intent == edit;
}

/// Does each of `Commits` in order, as one press, as a group's Reset puts
/// back each of its rows that moved with that row's own reset.
public sealed record SettingsSequenceCommit(IReadOnlyList<SettingsCommit> Commits) : SettingsCommit;

#endregion
