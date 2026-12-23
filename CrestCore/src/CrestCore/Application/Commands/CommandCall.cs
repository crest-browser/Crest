using CrestCore.Contracts;

namespace CrestCore.Application;

/// What a key, a button, a menu's row or an agent asks a command turn to do.
internal sealed record CommandCall(BrowserCommand Command);
