import type { Intent } from "@crest/contracts";

// #region Types

export interface SettingsSender {
    send(intent: Intent): Promise<unknown>;
}

// #endregion

/** Sends an edit through Settings, retaining the value the core reports if it refuses the edit. */
export class SettingsIntent {
    // #region Variables

    private readonly core: SettingsSender;

    // #endregion

    // #region Constructors

    /** Sends to the core that owns this Settings surface. */
    public constructor(connection: { readonly core: SettingsSender }) {
        this.core = connection.core;
    }

    // #endregion

    // #region Actions - Sending

    /** Sends the edit, leaving any refusal with the current core value. */
    public send(intent: Intent): void {
        void this.accepted(intent);
    }

    protected async accepted(intent: Intent): Promise<boolean> {
        try {
            await this.core.send(intent);
            return true;
        } catch {
            return false;
        }
    }

    // #endregion
}
