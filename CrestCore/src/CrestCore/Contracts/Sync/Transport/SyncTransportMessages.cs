namespace CrestCore.Contracts;

#region Intents

/// The cloud saved `Record`, and `Fields` are the server's of what it saved.
public sealed record SavedUpload(UploadedRecord Record, CloudRecordFields Fields);

/// The cloud holds a newer copy of `Reference` than the one an upload was made
/// over: `Record`, or null when the engine cannot read its envelope, with the
/// server fields of `Fields`.
public sealed record NewerCloudCopy(SyncRecordReference Reference, SyncRecord? Record, CloudRecordFields Fields);

#endregion

#region Queries

/// The fields the device store keeps of the records asked for; a record it
/// keeps none of is left out.
public sealed record CloudRecordFieldList(IReadOnlyList<CloudRecordFields> Records);

#endregion

#region Changes

/// The session took the records that waited, `Records` of them, leaving out
/// the ones `SyncRecordsSkipped` counts beside it.
public sealed record CloudArrivalsTaken(int Records) : Change;

/// The records an engine sends next, and `Waiting`, how many wait to be sent
/// with them. None are offered while the core first needs a full download or
/// the person's decision.
public sealed record UploadsOffered(IReadOnlyList<OfferedUpload> Uploads, int Waiting) : Change;

/// What the engine does next in its exchange with the cloud.
public sealed record SyncMoveDecided(SyncMove Move) : Change;

/// The cloud transport's state after the intent that answered it.
public sealed record CloudTransportChanged(CloudTransportState State) : Change;

#endregion

#region Models - Progress

/// `Sent` of the `Total` records an exchange has to send reached the cloud.
public sealed record SyncUploadProgress(int Sent, int Total);

#endregion

#region Rejections

/// The cloud transport state an installed release kept does not read. Nothing
/// was adopted.
public sealed record LegacyCloudStateUnreadable : Rejection {
    #region Variables

    /// What the person is told.
    [Localized]
    public string Message => "Crest couldn’t read the iCloud sync state an earlier version saved.";

    #endregion
}

/// Everything the cloud holds was downloaded, and some of it still waits to be
/// recovered.
public sealed record SyncDownloadIncomplete : Rejection {
    #region Variables

    /// What the person is told.
    [Localized]
    public string Message => "Some incoming changes still need to be recovered.";

    #endregion
}

#endregion

#region Models

/// A record to send, and the server fields to save it over, or null when the
/// cloud is not known to hold it.
public sealed record OfferedUpload(SyncRecord Record, CloudRecordFields? Over);

/// The server's fields of one uploaded record, as the transport archived
/// them, and the record schema the server copy carries, which the archive
/// leaves out. The transport uploads over them, so a save targets the
/// server's version.
public sealed record CloudRecordFields(string RecordName, byte[] Fields, int? SchemaVersion);

/// The cloud transport's state on this device. `RequiresFullPull` holds while
/// a download may have advanced the cursor past content the session never
/// took, until a full snapshot is applied. `AwaitsAccountDecision` pauses
/// sync after the account changed until the person chooses which copy to
/// keep. `OverwritesCloud` holds after the person chose this device's copy,
/// until every record it staged has uploaded: meanwhile fetched content is
/// not merged and a record the server changed is uploaded again.
/// `EngineState` is the sync engine's own saved state, which only the
/// transport reads. `IsAdopted` tells whether the state an installed
/// release kept in its file was carried into the device store yet.
public sealed record CloudTransportState(
    bool RequiresFullPull,
    bool AwaitsAccountDecision,
    bool OverwritesCloud,
    byte[]? EngineState,
    bool IsAdopted);

#endregion
