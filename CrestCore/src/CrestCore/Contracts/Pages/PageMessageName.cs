namespace CrestCore.Contracts;

/// The operations the isolated Settings and setup documents can request of their host.
public sealed class PageMessageName {
    #region Static Variables

    public static readonly PageMessageName Edit = new("edit");
    public static readonly PageMessageName Preview = new("preview");
    public static readonly PageMessageName Position = new("position");
    public static readonly PageMessageName Check = new("check");
    public static readonly PageMessageName Request = new("request");
    public static readonly PageMessageName Surface = new("surface");
    public static readonly PageMessageName Query = new("query");
    public static readonly PageMessageName Open = new("open");
    public static readonly PageMessageName Menu = new("menu");
    public static readonly PageMessageName Add = new("add");
    public static readonly PageMessageName Scan = new("scan");
    public static readonly PageMessageName Retry = new("retry");
    public static readonly PageMessageName Choose = new("choose");
    public static readonly PageMessageName Leave = new("leave");
    public static readonly PageMessageName Record = new("record");
    public static readonly PageMessageName NextKey = new("nextKey");

    public static IReadOnlyList<PageMessageName> All { get; } = [
        Edit, Preview, Position, Check, Request, Surface, Query, Open, Menu, Add, Scan, Retry, Choose, Leave, Record, NextKey
    ];

    #endregion

    #region Variables

    public string Name { get; }

    #endregion

    #region Constructors

    private PageMessageName(string name) => Name = name;

    #endregion
}
