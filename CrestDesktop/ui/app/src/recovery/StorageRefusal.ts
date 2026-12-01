import { RejectionResponder } from "@crest/contracts";

/**
 * Recognizes the core's refusals to open its session, as the Mac's
 * `BrowserSessionStartupFailure` reads them, answering whether a newer Crest
 * wrote the file.
 */
export class StorageRefusal extends RejectionResponder<void, boolean> {
    // #region Actions - Recognizing

    public override storageUnreadable(): false {
        return false;
    }

    public override storageRestoreInterrupted(): false {
        return false;
    }

    public override storageFromNewerApp(): true {
        return true;
    }

    // #endregion
}
