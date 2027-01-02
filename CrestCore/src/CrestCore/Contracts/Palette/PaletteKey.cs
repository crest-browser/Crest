namespace CrestCore.Contracts;

/// An editor gesture, after the native field has interpreted its physical keys.
/// The generated values let hosts try the same actions in order without a query
/// or a new rank for each key repeat.
public sealed class PaletteKey {
    #region Static Variables

    public static readonly PaletteKey Forward = new("forward", [PaletteKeyAction.NextRow], waitsForAnswer: true);
    public static readonly PaletteKey Backward = new("backward", [PaletteKeyAction.PreviousRow]);
    public static readonly PaletteKey NextSection = new("nextSection", [PaletteKeyAction.NextGroup]);
    public static readonly PaletteKey PreviousSection = new("previousSection", [PaletteKeyAction.PreviousGroup]);
    public static readonly PaletteKey Tab = new("tab", [PaletteKeyAction.TakeTabOffer], waitsForAnswer: true);
    public static readonly PaletteKey Right = new("right", [PaletteKeyAction.AcceptCompletion, PaletteKeyAction.EditAddress]);
    public static readonly PaletteKey End = new("end", [PaletteKeyAction.AcceptCompletion]);
    public static readonly PaletteKey Escape = new("escape", [PaletteKeyAction.LeaveScope, PaletteKeyAction.RejectCompletion]);
    public static readonly PaletteKey EmptyBackspace = new("emptyBackspace", [PaletteKeyAction.LeaveScope]);
    public static readonly PaletteKey Forget = new("forget", [PaletteKeyAction.ForgetResult]);
    public static readonly PaletteKey Enter = new("enter", [PaletteKeyAction.RunSelection], picks: true);
    public static readonly PaletteKey EnterLocation = new("enterLocation", [PaletteKeyAction.RunLocation], picks: true);

    public static IReadOnlyList<PaletteKey> All { get; } = [
        Forward, Backward, NextSection, PreviousSection, Tab, Right, End, Escape, EmptyBackspace, Forget, Enter, EnterLocation
    ];

    #endregion

    #region Variables

    public string Name { get; }
    public IReadOnlyList<PaletteKeyAction> Actions { get; }

    /// Keep this press for the first answer to the edit. Any later edit cancels it.
    public bool WaitsForAnswer { get; }

    /// A failed pick needs a refusal. Navigation can quietly stay where it was.
    public bool Picks { get; }

    #endregion

    #region Constructors

    private PaletteKey(string name, IReadOnlyList<PaletteKeyAction> actions, bool waitsForAnswer = false, bool picks = false) {
        Name = name;
        Actions = actions;
        Picks = picks;
        WaitsForAnswer = waitsForAnswer || picks;
    }

    #endregion
}

/// One operation on the live field or the current frame. Return false when
/// unavailable so the next action or the native editor can take the press.
[HasVisitor]
public sealed class PaletteKeyAction {
    #region Static Variables

    public static readonly PaletteKeyAction NextRow = new("nextRow");
    public static readonly PaletteKeyAction PreviousRow = new("previousRow");
    public static readonly PaletteKeyAction NextGroup = new("nextGroup");
    public static readonly PaletteKeyAction PreviousGroup = new("previousGroup");
    public static readonly PaletteKeyAction TakeTabOffer = new("takeTabOffer");
    public static readonly PaletteKeyAction AcceptCompletion = new("acceptCompletion");
    public static readonly PaletteKeyAction EditAddress = new("editAddress");
    public static readonly PaletteKeyAction LeaveScope = new("leaveScope");
    public static readonly PaletteKeyAction RejectCompletion = new("rejectCompletion");
    public static readonly PaletteKeyAction ForgetResult = new("forgetResult");
    public static readonly PaletteKeyAction RunSelection = new("runSelection");
    public static readonly PaletteKeyAction RunLocation = new("runLocation");

    public static IReadOnlyList<PaletteKeyAction> All { get; } = [
        NextRow, PreviousRow, NextGroup, PreviousGroup, TakeTabOffer, AcceptCompletion, EditAddress, LeaveScope, RejectCompletion,
        ForgetResult, RunSelection, RunLocation
    ];

    #endregion

    #region Variables

    public string Name { get; }

    #endregion

    #region Constructors

    private PaletteKeyAction(string name) => Name = name;

    #endregion
}
