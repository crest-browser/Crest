import {
    type AnswerOfQuery,
    type LookTilesAnswer,
    type Query,
    readLookTilesAnswer,
    readSpaceCustomization,
    SetupWalkStep,
    type SpaceCustomization,
    WireWriter,
    writeLookEditorQuery,
} from "@crest/contracts";

import type { DraftSession } from "../setup/SetupSpaceDraft.svelte";
import { PageConnection } from "./PageConnection";

/** Only the active draft and the paint catalog cross into the editor. */
export class SpacePageConnection extends PageConnection implements DraftSession {
    // #region Variables

    public spaceId = $state<string>();
    public title: string | null = null;
    public coreVersion = $state(0);
    public setupDraft = $state.raw<{ spaces: { spaceId: string; customization: SpaceCustomization }[] } | null>(null);
    public readonly state = this;
    public presentedCatalogs!: { looks: { current: LookTilesAnswer } };

    // #endregion

    // #region Constructors

    public constructor() {
        super();
        this.receive((reader) => {
            const spaceId = reader.readGuid();
            this.title = reader.readBool() ? SetupWalkStep.yourSpace.title : null;
            const customization = readSpaceCustomization(reader);
            if (reader.readPresence()) this.presentedCatalogs = { looks: { current: readLookTilesAnswer(reader) } };
            this.setupDraft = { spaces: [{ spaceId, customization }] };
            this.coreVersion++;
            this.spaceId = spaceId;
        });
    }

    // #endregion

    // #region Actions - Paint

    public async query<Q extends Query>(question: Q): Promise<AnswerOfQuery<Q>> {
        return this.prepareQuery(question).ask();
    }

    public prepareQuery<Q extends Query>(
        question: Q,
    ): { readonly bytes: Uint8Array; ask(): Promise<AnswerOfQuery<Q>> } {
        const writer = new WireWriter();
        const decode = writeLookEditorQuery(writer, question);
        const bytes = writer.toBytes();
        return {
            bytes,
            ask: async () => {
                const reader = this.reader(await this.post(this.messages.query, this.encode(bytes)));
                const answer = decode(reader);
                reader.ensureEnd();
                return answer;
            },
        };
    }

    // #endregion
}
