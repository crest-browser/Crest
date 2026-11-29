using CrestCore.Application;

namespace CrestCore.Contracts;

/// What General settings shows while the system reads `Reading` about the
/// default browser, and the way `Platform` offers to make Crest the default
/// from there (`DevicePlatform.DefaultBrowserRequest`), or none where it
/// would not help: Crest already is, or the system cannot list it.
public sealed record DefaultBrowserPresentation(DevicePlatform Platform, DefaultBrowserReading Reading)
    : StandaloneQuery<DefaultBrowserDisplay> {
    #region Actions - Answering

    internal override DefaultBrowserDisplay Answer(StandaloneContext context) => new(Reading, Reading.RequestOn(Platform));

    #endregion
}
