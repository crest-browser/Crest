using CrestCore.Application;

namespace CrestCore.Contracts;

/// The own page of `Step`.
public sealed record SetupStepPlace(SetupWalkStep Step) : SetupPlace {
    #region Actions - Walking

    /// This place belongs to `Step`.
    internal override SetupWalkStep? Within() => Step;

    /// At `Step`'s index in `walk`, depth zero.
    internal override (int Step, int Depth) Position(SetupWalkContext walk) => (walk.IndexOf(Step), 0);

    /// A step the walk no longer takes gives way to the next one it takes,
    /// as Your Space gives way to Spaces once a browser brings Spaces in.
    internal override SetupPlace Following(SetupWalkContext walk) =>
        walk.Takes(Step) ? this : new SetupStepPlace(walk.Nearest(Step));

    /// Back to the previous taken step, or to the welcome from the first step.
    internal override SetupOfferedButton? Leading(SetupWalkContext walk) => walk.Offer(SetupButton.Back,
        walk.Showing(walk.Before(Step) is { } before ? new SetupStepPlace(before) : new SetupWelcomePlace()));

    /// Continue to the next taken step, or finish from the last step.
    internal override SetupOfferedButton Forward(SetupWalkContext walk) => walk.After(Step) is { } next
        ? walk.Offer(SetupButton.Continue, walk.Showing(new SetupStepPlace(next)))
        : walk.Finishing();

    /// The Space `Step`'s page edits in `walk`, or null.
    internal override Guid? EditedSpace(SetupWalkContext walk) => Step.EditedSpace(walk);

    #endregion
}
