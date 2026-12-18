namespace CrestCore.Contracts;

/// The share a tab menu's row was drawn for: the capture, its session, and the
/// revision the person saw. A menu left open sends nothing once the Space
/// offers a different share, so a row drawn for one meeting never moves a
/// capture another started after it.
public sealed record TabSharingSwitchPin(Guid CapturingPageId, Guid SessionId, long Revision);
