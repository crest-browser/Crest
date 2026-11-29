using CrestCore.Contracts;

namespace CrestCore.Application;

/// A row that chooses one of several options from a menu: the options this
/// device offers, in order, which of them is chosen now, each option's title
/// and icon, and the intent that chooses it, which picking it commits at once.
/// `TOption` is what the row chooses among, such as a fixed set's members or
/// the session's Spaces.
internal sealed class MenuChoiceRowDescription<TOption> : SettingsRowDescription {
    #region Variables

    private readonly Func<SettingsPageContext, IReadOnlyList<TOption>> options;
    private readonly Func<SettingsPageContext, TOption, bool> isSelected;
    private readonly Func<TOption, SettingsText> title;
    private readonly Func<TOption, MenuIcon?> icon;
    private readonly Func<SettingsPageContext, TOption, Intent> choosing;

    #endregion

    #region Constructors

    internal MenuChoiceRowDescription(SettingsItem item, Func<SettingsPageContext, IReadOnlyList<TOption>> options,
        Func<SettingsPageContext, TOption, bool> isSelected, Func<TOption, SettingsText> title,
        Func<SettingsPageContext, TOption, Intent> choosing, Func<TOption, MenuIcon?>? icon = null,
        Func<SettingsPageContext, bool>? offered = null, Func<SettingsPageContext, bool>? enabled = null)
        : base(item, offered, enabled) {
        this.options = options;
        this.isSelected = isSelected;
        this.title = title;
        this.choosing = choosing;
        this.icon = icon ?? (_ => null);
    }

    #endregion

    #region Actions - Answering

    protected override SettingsControl Control(SettingsPageContext context) => new SettingsMenuControl([
        .. options(context).Select(option => new SettingsOption(title(option), icon(option), isSelected(context, option),
            new SettingsImmediateCommit(choosing(context, option))))
    ]);

    #endregion
}
