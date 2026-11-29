namespace CrestCore.Contracts;

/// A menu built by the core: the ordered rows a platform presents.
public sealed record MenuAnswer(IReadOnlyList<MenuRow> Rows);

#region Rows

/// One row of a `MenuAnswer`: an action, toggle, submenu, informational note,
/// section header, or separator.
[ContractUnion(HasVisitor = true)]
public abstract record MenuRow;

/// An actionable menu row that performs `Choice` when selected.
public sealed record MenuActionRow(
    MenuTitle Title,
    MenuIcon Icon,
    MenuChoice Choice,
    bool IsEnabled = true,
    bool IsDestructive = false,
    KeyCombination? Keys = null,
    bool IsOptionAlternate = false) : MenuRow;

/// A checkable menu row whose state is `IsChecked` and that performs `Choice`
/// when toggled.
public sealed record MenuToggleRow(
    MenuTitle Title,
    MenuIcon Icon,
    MenuChoice Choice,
    bool IsChecked,
    bool IsEnabled = true,
    KeyCombination? Keys = null,
    bool IsOptionAlternate = false) : MenuRow;

/// A submenu row opening nested `Items`.
public sealed record MenuSubmenuRow(
    MenuTitle Title,
    MenuIcon Icon,
    IReadOnlyList<MenuRow> Items,
    bool IsEnabled = true) : MenuRow;

/// A non-interactive informational row with a title and icon, such as a
/// selection count header.
public sealed record MenuNoteRow(MenuTitle Title, MenuIcon Icon) : MenuRow;

/// A section heading grouping the rows below it.
public sealed record MenuSectionHeaderRow(MenuTitle Title) : MenuRow;

/// A visual divider between groups of rows.
public sealed record MenuSeparatorRow() : MenuRow;

#endregion

#region Icons

/// The icon drawn beside a menu row.
[ContractUnion(HasVisitor = true)]
public abstract record MenuIcon;

/// A monochrome SF Symbol icon.
public sealed record SymbolMenuIcon(string Symbol) : MenuIcon;

/// An SF Symbol icon tinted with a brand color, such as a folder icon.
public sealed record TintedSymbolMenuIcon(string Symbol, BrandColor Tint) : MenuIcon;

/// A Space's crest rendered with its symbol and branding.
public sealed record SpaceCrestMenuIcon(string Symbol, SpaceBranding Branding) : MenuIcon;

#endregion

#region Titles

/// A menu row's title, resolved directly into localized text in Swift and
/// English text in TypeScript when decoded from the wire.
[ContractUnion(ResolvesToText = true)]
public abstract record MenuTitle;

/// A plain title taken from a `MenuLabel`.
public sealed record MenuLabelTitle(MenuLabel Label) : MenuTitle;

/// A title taken from a `ShortcutCommand`, preferring its `MenuTitle` over its
/// `Title`.
[LocalizedSource(nameof(ShortcutCommand.MenuTitle), Fallback = nameof(ShortcutCommand.Title))]
public sealed record MenuCommandTitle(ShortcutCommand Command) : MenuTitle;

/// A counted title formatting a `MenuLabel` with `Count`.
public sealed record MenuCountTitle(MenuLabel Label, int Count) : MenuTitle;

/// A named title formatting a `MenuLabel` with `Argument`.
public sealed record MenuNamedTitle(MenuLabel Label, string Argument) : MenuTitle;

/// A literal title supplied directly, such as a Space or folder name.
public sealed record MenuLiteralTitle(string Text) : MenuTitle;

#endregion

#region Choices

/// What choosing a menu row asks the core to do. Concrete choices are added
/// alongside the menu queries that produce them.
[ContractUnion]
public abstract record MenuChoice;

#endregion
