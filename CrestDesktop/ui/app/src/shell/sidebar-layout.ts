import { SidebarLayoutStore } from "./SidebarLayoutStore";

/** Re-exported for BrowserWindow outside this sweep. */
export const initialSidebarWidth = SidebarLayoutStore.shared.initialWidth.bind(SidebarLayoutStore.shared);

/** Re-exported for BrowserWindow outside this sweep. */
export const initialSidebarIsPresented = SidebarLayoutStore.shared.initialIsPresented.bind(SidebarLayoutStore.shared);

/** Re-exported for BrowserWindow outside this sweep. */
export const captureSidebar = SidebarLayoutStore.shared.capture.bind(SidebarLayoutStore.shared);
