using CrestCore.Application;

namespace CrestCore.Contracts;

/// The engine can send up to `Most` records now, and asks which. Every edit
/// accepted so far is staged and what arrived is taken first, so each record
/// is its newest version. Answers `UploadsOffered`. A record stays offered
/// until `SettleUploads` says what became of it, so an answer that is lost
/// costs nothing but sending it again.
public sealed record OfferUploads(int Most) : SyncEngineIntent {
    #region Actions - Sync

    internal override IReadOnlyList<Change> Apply(SyncExchange exchange) => exchange.Offer(Most);

    #endregion
}
