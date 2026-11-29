import { FollowedStore } from "./core/FollowedStore";

/**
 * A reader of a store that lives outside Svelte (`FollowedStore.reader`):
 * calling it inside a `$derived`, an `$effect` or a template expression reads
 * the store and runs that expression again whenever the store tells its
 * listeners. Read anywhere else, it answers the value without following it.
 */
export const reader = FollowedStore.reader;
