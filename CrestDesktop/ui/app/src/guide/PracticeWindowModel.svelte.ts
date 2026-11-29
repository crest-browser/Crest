import type { Session } from "../boot";
import { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuLayer } from "../shell/ContextMenu/MenuLayer.svelte";
import { HeldModifiers } from "../shell/HeldModifiers.svelte";
import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
import { SidebarCommandContext } from "../shell/Sidebar/SidebarCommandContext";
import { SidebarMenus } from "../shell/Sidebar/SidebarMenus";
import { WindowSidebar } from "../shell/Sidebar/WindowSidebar.svelte";
import { WindowContents } from "../shell/WindowContents.svelte";
import { WindowClipboard } from "../WindowClipboard";
import { PracticeActionPerformer } from "./PracticeActionPerformer";

/**
 * Getting Started's practice window as a window of its own, as the Mac's
 * BrowserGettingStartedPracticeWindow is: its sidebar, the sidebar's menus,
 * which ask the core under the practice's own window on the browser window's
 * menu layer, and what performs what the core asks of the practice window,
 * which the read model hands over for as long as the practice shows. The
 * practice is never the window in use, so a request that names no window is
 * the browser window's.
 */
export class PracticeWindowModel {
    // #region Static Variables

    /** The practice window's focus, which it never has: the browser window that holds it does. */
    private static readonly focus = { isFocused: false } as const;

    // #endregion

    // #region Variables

    /** The practice window's sidebar, which its menus rename, select and ask in. */
    public readonly sidebar: WindowSidebar;

    /** The practice sidebar's menus. */
    public readonly menus: SidebarMenus;

    /** What the practice sidebar asks, such as before a folder goes, over the practice window as over a real one. */
    public readonly questions: WindowQuestions;

    // #endregion

    // #region Constructors

    /** The practice window over `session`, the practice's own, whose menus open on `layer`. */
    public constructor(session: Session, layer: MenuLayer) {
        this.questions = new WindowQuestions(session);
        this.sidebar = new WindowSidebar(session, new WindowContents(session), new HeldModifiers(), this.questions);
        const context = new SidebarCommandContext(session, this.sidebar);
        this.menus = new SidebarMenus(session, this.sidebar, new CoreMenuPresenter(session, context, layer));
        const performer = new PracticeActionPerformer(this.sidebar, new WindowClipboard(session.shell));
        $effect(() =>
            session.core.state.platformActions.attach(session.windowId, performer, PracticeWindowModel.focus),
        );
    }

    // #endregion
}
