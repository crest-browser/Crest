import { mount, unmount } from "svelte";

import { Catalog } from "@crest/contracts";
import { DesignStylesheet } from "@crest/design";

import DesktopSettingsView from "./DesktopSettingsView.svelte";
import { DocumentPage, PageConnection } from "./PageConnection";
import SetupPageView from "./SetupPageView.svelte";
import "../styles.css";
import "../capsule-buttons.css";
import "../settings/settings.css";
import "../accessibility.css";

/** Entry point for the isolated page host. */
export default class CrestPages {
    // #region Static Variables

    private static generation = 0;
    private static view?: ReturnType<typeof mount>;

    // #endregion

    // #region Actions - Presenting

    public static mount(): void {
        Catalog.apply(document.documentElement);
        DesignStylesheet.shared.install();
        const scheme = matchMedia("(prefers-color-scheme: dark)");
        const apply = (): void => {
            document.documentElement.dataset.appearance = scheme.matches ? "dark" : "light";
        };
        apply();
        scheme.addEventListener("change", apply);
    }

    // #endregion

    // #region Actions - Rendering

    public static render(page: DocumentPage, generation: number, payload: string, top: number, id: string): void {
        if (generation !== this.generation) {
            this.generation = generation;
            if (this.view) void unmount(this.view);
            this.view =
                page === DocumentPage.settings
                    ? mount(DesktopSettingsView, { target: document.body })
                    : mount(SetupPageView, { target: document.body, props: { page } });
        }
        PageConnection.render(payload, top, id, generation);
    }

    // #endregion
}
