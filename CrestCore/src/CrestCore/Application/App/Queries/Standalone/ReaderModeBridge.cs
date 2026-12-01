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
            const readerDocument = globalThis.__crestReaderDocument;
            const matchesDocument = readerDocument?.key === documentKey;

            """;
        return new(
            new(invoke + """
                // A live document can move between windows with Reader still open.
                const current = readerDocument ?? { key: documentKey, isActive: false };
                if (!readerDocument) {
                    globalThis.__crestReaderDocument = current;
                    addEventListener("pagehide", () => {
                        reader("deactivate");
                        delete globalThis.__crestReaderDocument;
                    }, { once: true });
                }
                return current.isActive || reader("availability") ? current : false;
                """, ReaderModeState.Checking, ReaderModeState.Available, ReaderModeState.Unavailable),
            new(invoke + """
                if (!matchesDocument) return null;
                if (!reader("activate")) return false;
                readerDocument.isActive = true;
                return readerDocument;
                """, ReaderModeState.Activating, ReaderModeState.Active, ReaderModeState.Unavailable, ArticleUnavailable),
            new(invoke + """
                if (!matchesDocument) return null;
                if (!reader("deactivate")) return null;
                readerDocument.isActive = false;
                return reader("availability") ? readerDocument : false;
                """, ReaderModeState.Active, ReaderModeState.Available, ReaderModeState.Active, PresentationFailed));
    }

    #endregion
}
