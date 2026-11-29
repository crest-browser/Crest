import { TabIconImages } from "./TabIconImages";

/**
 * Icons bundled for tabs whose pages never load, by tab
 * (`TabIconImages.bundled`): the Getting Started practice's tabs wear the
 * marks shipped for them.
 */
export const bundledTabIcons = TabIconImages.shared.bundled;

/** The icon the window last drew for a tab, or null, without asking its page again (`TabIconImages.cached`). */
export const cachedTabIcon = TabIconImages.cached;
