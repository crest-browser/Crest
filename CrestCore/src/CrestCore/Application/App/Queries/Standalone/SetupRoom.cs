using CrestCore.Application;

namespace CrestCore.Contracts;

/// The room setup's window sits in, in the colors of `Look`, or of Crest's
/// own house before there is a look, as the Mac's `BrowserSetupPaperRoom`
/// draws it. It reads no state, so a host may ask it without an app.
public sealed record SetupRoom(SpaceBranding? Look) : StandaloneQuery<SetupRoomPaint> {
    #region Actions - Answering

    internal override SetupRoomPaint Answer(StandaloneContext context) => (Look ?? SpaceHouse.Crest.Look).SetupRoom();

    #endregion
}
