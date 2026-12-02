using CrestCore.Application;

namespace CrestCore.Contracts;

/// A row of the menu of a row on a Settings page the core draws, as the
/// desktop offers it: copying the link to that row. `All` is append-only,
/// since a row travels as its index.
public sealed class SettingsRowMenuAction {
    #region Static Variables

    /// Copies the row's canonical settings link as plain text. It is a Crest
    /// address, not a page's, so it does not go through Super Copy.
    public static readonly SettingsRowMenuAction CopyLink = new(name: "copyLink", MenuLabel.CopyLink, symbol: "link",
        perform: (link, turn) => turn.Request(new CopyPlainText(link.Address)));

    public static IReadOnlyList<SettingsRowMenuAction> All { get; } = [CopyLink];

    #endregion

    #region Variables

    /// The row's stable name.
    public string Name { get; }

    /// What the row is called.
    public MenuLabel Label { get; }

    /// The SF Symbol beside the row.
    public string Symbol { get; }

    /// What choosing the row does for the settings row's link, in the turn it
    /// was chosen in.
    private readonly Action<SettingsLink, MenuTurn> perform;

    #endregion

    #region Constructors

    private SettingsRowMenuAction(string name, MenuLabel label, string symbol, Action<SettingsLink, MenuTurn> perform) {
        Name = name;
        Label = label;
        Symbol = symbol;
        this.perform = perform;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsRowMenuAction? Named(string? name) => All.FirstOrDefault(action => action.Name == name);

    #endregion

    #region Actions - Menus

    /// The row for the settings row `Item` in `Section` on `Destination`.
    internal MenuRow Row(SettingsDestination destination, SettingsSection section, SettingsItem item) =>
        new MenuActionRow(Label.Plain(), new SymbolMenuIcon(Symbol),
            new SettingsRowMenuChoice(destination, section, item, this));

    /// Does what choosing the row asks for the settings row `link` names.
    internal void Run(SettingsLink link, MenuTurn turn) => perform(link, turn);

    #endregion
}
