import { untrack } from "svelte";

import {
    AdoptLinkPreferences,
    type Intent,
    type LinkBehavior,
    type LinkPreferences,
    SetLinkBehavior,
} from "@crest/contracts";

import type { Session } from "../boot";
import { coreState } from "../use-core";

/** Sends `intent`; a refusal leaves the setting as it was. */
export function send(session: Session, intent: Intent) {
    void session.core.send(intent).catch(() => {});
}

/** The device's link preferences, which the core publishes once asked. Call during initialization. */
export function useLinkPreferences(session: () => Session): {
    readonly current: LinkPreferences | null;
    readonly setBehavior: (behavior: LinkBehavior, isOn: boolean) => void;
} {
    const links = $derived(coreState(session()).links);
    $effect(() => {
        if (!links) untrack(() => send(session(), AdoptLinkPreferences({ preferences: null })));
    });
    return {
        get current() {
            return links;
        },
        setBehavior: (behavior, isOn) => send(session(), SetLinkBehavior({ behavior, isOn })),
    };
}
