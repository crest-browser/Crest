import { createSubscriber } from "svelte/reactivity";

/** Reads subscribe only in a tracked expression. For in-place stores, derive
 * the item being read so Svelte can compare it across updates. */
export class FollowedStore<T> {
    // #region Variables

    private readonly track: () => void;
    private readonly read: () => T;

    /** The store's value, followed where Svelte tracks what it reads. */
    public get current(): T {
        this.track();
        return this.read();
    }

    // #endregion

    // #region Constructors

    public constructor(subscribe: (listener: () => void) => () => void, read: () => T) {
        this.track = createSubscriber(subscribe);
        this.read = read;
    }

    // #endregion

    // #region Actions - Reading

    /** A reader of the store: calling it reads `current`. */
    public static reader<T>(subscribe: (listener: () => void) => () => void, read: () => T): () => T {
        const store = new FollowedStore(subscribe, read);
        return (): T => store.current;
    }

    // #endregion
}
