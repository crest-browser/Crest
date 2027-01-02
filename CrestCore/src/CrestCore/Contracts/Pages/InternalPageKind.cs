using static CrestCore.Contracts.PageMessageName;

namespace CrestCore.Contracts;

/// The renderer reuses a document across pages. Its current page limits the messages the host accepts.
public sealed class InternalPageKind {
    #region Static Variables

    public static readonly InternalPageKind Settings = new("settings", Edit, Position, Preview, Query, Surface, Open, Check, Request, Menu, Choose, Record, NextKey);
    public static readonly InternalPageKind Home = new("home", Edit, Check, Request);
    public static readonly InternalPageKind Bring = new("bring", Scan, Retry, Choose, Leave);
    public static readonly InternalPageKind Review = new("review", Edit, Open);
    public static readonly InternalPageKind Space = new("space", Edit, Query);
    public static readonly InternalPageKind Spaces = new("spaces", Menu, Open, Add);

    public static IReadOnlyList<InternalPageKind> All { get; } = [Settings, Home, Bring, Review, Space, Spaces];

    #endregion

    #region Variables

    public string Name { get; }
    public IReadOnlyList<PageMessageName> Messages { get; }

    #endregion

    #region Constructors

    private InternalPageKind(string name, params PageMessageName[] messages) {
        Name = name;
        Messages = messages;
    }

    #endregion
}
