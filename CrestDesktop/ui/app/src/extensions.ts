import { ExtensionPages } from "./ExtensionPages";
import { ExtensionStore } from "./ExtensionStore";

export type { ExtensionRemoval, ExtensionReview } from "./ExtensionStore";

/** The window's extension store, shared with the install review. */
export const extensions = new ExtensionStore();

/** The destinations the engine provides for extensions. */
export const extensionPages = new ExtensionPages();

/** Compatibility for the extension surfaces during migration. */
export const change = extensions.change.bind(extensions);

/** Compatibility for the extension surfaces during migration. */
export const openExtensionPage = extensions.openPage.bind(extensions);
