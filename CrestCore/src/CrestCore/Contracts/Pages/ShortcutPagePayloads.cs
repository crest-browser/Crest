namespace CrestCore.Contracts;

/// The editor keeps a search's matches across edits while the offered commands stay the same.
[PagePayload]
public sealed record ShortcutsPageSnapshot(ReadShortcutSettings Initial, int Revision, bool IsCustomized,
    IReadOnlyList<BrowserCommand> Offered);

/// The visible control in the document that should receive the next native key press.
[PagePayload]
public sealed record ShortcutCaptureRequest(bool CanClear, double Left, double Top, double Width, double Height);

[PagePayload]
public sealed record ShortcutCapture(bool Clears, KeyCombination? Keys);

[PagePayload]
public sealed record ShortcutMenuRequest(ShortcutRowMenu Menu, double X, double Y);
