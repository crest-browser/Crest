import { PreviewState } from "./PreviewState.svelte";

export { PreviewState };

/** Sidebar callers still receive the original row event port. */
export const previewHandlers = PreviewState.rowEvents;

/** The window sidebar’s preview. */
export const tabPreview = PreviewState.shared;
