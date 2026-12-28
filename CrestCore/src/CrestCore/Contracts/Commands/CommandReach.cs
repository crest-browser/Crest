namespace CrestCore.Contracts;

/// Where a command still runs while no browser window has the keyboard, by
/// what does have it, which only the platform knows. A command that needs a
/// browser window has none.
internal sealed class CommandReach {
    #region Static Variables

    /// Whatever has the keyboard, or nothing, as opening a window does.
    internal static readonly CommandReach Anywhere = new(_ => true);

    /// Nothing has the keyboard, so the platform brings a browser window
    /// forward for the command.
    internal static readonly CommandReach BringsWindow = new(fronts => fronts.Count == 0);

    /// Any window of the application, as closing it does.
    internal static readonly CommandReach OwnWindow = new(fronts => fronts.Any(front => front.IsWindow));

    /// A Quick Window, with a page or without one yet.
    internal static readonly CommandReach QuickWindow = new(fronts => fronts.Contains(CommandFront.QuickWindow));

    #endregion

    #region Variables

    private readonly Func<IReadOnlyList<CommandFront>, bool> reaches;

    #endregion

    #region Constructors

    private CommandReach(Func<IReadOnlyList<CommandFront>, bool> reaches) => this.reaches = reaches;

    #endregion

    #region Actions - Reading

    /// Whether the command runs where `fronts` have the keyboard and no
    /// browser window does.
    internal bool Includes(IReadOnlyList<CommandFront> fronts) => reaches(fronts);

    #endregion
}
