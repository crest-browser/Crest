import { WindowNotices } from "./WindowNotices";

export type { WindowNotice } from "./WindowNotices";

export const notices = WindowNotices.shared;
export const failureNotice = WindowNotices.shared.failure;
