import { spaceAccess } from "./SpaceAccess";

// Settings uses these names to read the document's Space access.
export const failureMessages = spaceAccess.failureMessages;
export const isAuthenticating = spaceAccess.isAuthenticating.bind(spaceAccess);
export const isLocked = spaceAccess.isLocked.bind(spaceAccess);
export const unlockSpace = spaceAccess.unlockSpace.bind(spaceAccess);
export const useAccessFailure = spaceAccess.useAccessFailure.bind(spaceAccess);
