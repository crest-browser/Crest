using CrestCore.Contracts;

namespace CrestCore.Application;

/// One row of a Settings page as the core describes it: its item, when this
/// device offers it, when the person can change it, and, from each kind of
/// row, the control that shows and changes its value.
internal abstract class SettingsRowDescription {
    #region Variables

    /// What the row is.
    internal SettingsItem Item { get; }

    private readonly Func<SettingsPageContext, bool> offered;
    private readonly Func<SettingsPageContext, bool> enabled;

    #endregion

    #region Constructors

    /// A row offered wherever `offered` says, every device when it is null,
    /// and enabled wherever `enabled` says, always when it is null.
    protected SettingsRowDescription(SettingsItem item, Func<SettingsPageContext, bool>? offered,
        Func<SettingsPageContext, bool>? enabled) {
        Item = item;
        this.offered = offered ?? (_ => true);
        this.enabled = enabled ?? (_ => true);
    }

    #endregion

    #region Abstract Methods

    /// The control that shows the row's value in `context` and changes it.
    protected abstract SettingsControl Control(SettingsPageContext context);

    #endregion

    #region Actions - Answering

    /// The row as `context` shows it, or null where it is not offered.
    internal SettingsRow? Row(SettingsPageContext context) => offered(context)
        ? new SettingsRow(Item, Item.TitleText, Item.SubtitleText, enabled(context), Control(context))
        : null;

    #endregion
}
