import type { WebsiteDataRead } from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

/** How long a deletion may take before it counts as not done. */
const deletionWait = 60_000;

/** Whether the deletion `requestId` erased everything, once the core says it finished. */
export function deletion(core: CrestCore, requestId: string): Promise<boolean> {
    return answer(core, core.state.deletions, requestId).then((deleted) => deleted ?? false);
}

/** The sites the read `requestId` found, once the core lists them, or null when it never does. */
export function websiteData(core: CrestCore, requestId: string): Promise<WebsiteDataRead | null> {
    return answer(core, core.state.websiteDataReads, requestId);
}

/** What the core answers `requestId` with in `answers`, taken out once it does, or null after the wait. */
function answer<T>(core: CrestCore, answers: Map<string, T>, requestId: string): Promise<T | null> {
    return new Promise((resolve) => {
        const settle = () => {
            if (!answers.has(requestId)) return false;
            const found = answers.get(requestId) as T;
            answers.delete(requestId);
            stop();
            clearTimeout(timer);
            resolve(found);
            return true;
        };
        const stop = core.state.subscribe(settle);
        const timer = setTimeout(() => {
            stop();
            resolve(null);
        }, deletionWait);
        settle();
    });
}
