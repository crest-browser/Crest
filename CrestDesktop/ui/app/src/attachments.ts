import { Portal } from "./Portal";

/**
 * Moves the element into `target` while it shows, as React's `createPortal`
 * did, for a surface that must stand over everything the window draws:
 * `<div {@attach portal()}>` (`Portal.to`).
 */
export const portal = Portal.to;
