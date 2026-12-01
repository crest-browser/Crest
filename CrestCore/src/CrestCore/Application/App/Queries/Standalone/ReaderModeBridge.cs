using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// One isolated evaluation and the states it reports while running and when it settles.
public sealed record ReaderModeStep(string Source, ReaderModeState Pending, ReaderModeState Success,
    ReaderModeState Failure, string? FailureMessage = null);

/// The desktop Reader session's evaluations, as the shared BrowserReaderModeSession runs them.
public sealed record ReaderModeSteps(ReaderModeStep Probe, ReaderModeStep Show, ReaderModeStep Hide);

#endregion

/// Supplies Reader's shared extractor and renderer with the desktop host's document binding.
public sealed record ReaderModeBridge : StandaloneQuery<ReaderModeSteps> {
    #region Static Variables

    private const string ArticleUnavailable = "Reader Mode is not available for this page.";
    private const string PresentationFailed = "This page could not be presented in Reader Mode.";

    #endregion

    #region Actions - Answering

    internal override ReaderModeSteps Answer(StandaloneContext context) {
        var source = ContentBridge.ReaderMode.Script(includeTestingHooks: false).Source;
        var invoke = $$"""
            const readerModeLabel = "Reader Mode";
            const readerModePrintLayout = true;
            const reader = (action) => {
            {{source}}
            };

            """;
        return new(
            new(invoke + """
                // Restore a document retained by history before probing it again.
                reader("deactivate");
                globalThis.__crestReaderDocumentKey = documentKey;
                return reader("availability");
                """, ReaderModeState.Checking, ReaderModeState.Available, ReaderModeState.Unavailable),
            new(invoke + """
                if (documentKey !== globalThis.__crestReaderDocumentKey) return null;
                if (!reader("activate")) return false;
                addEventListener("pagehide", globalThis.__crestReaderPageHide ??= () => reader("deactivate"));
                return true;
                """, ReaderModeState.Activating, ReaderModeState.Active, ReaderModeState.Unavailable, ArticleUnavailable),
            new(invoke + """
                if (documentKey !== globalThis.__crestReaderDocumentKey) return null;
                if (!reader("deactivate")) return null;
                return reader("availability");
                """, ReaderModeState.Active, ReaderModeState.Available, ReaderModeState.Active, PresentationFailed));
    }

    #endregion
}
