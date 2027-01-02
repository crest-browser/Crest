import { mount, unmount } from "svelte";

import { Catalog, InternalPageKind } from "@crest/contracts";
import { DesignStylesheet } from "@crest/design";

import DesktopSettingsView from "./DesktopSettingsView.svelte";
import SetupPageView from "./SetupPageView.svelte";
import "../styles.css";
import "../capsule-buttons.css";
import "../settings/settings.css";
import "../accessibility.css";

/** Entry point for the isolated page host. */
export default class CrestPages {
    // #region Static Variables

    private static generation = 0;
    private static view: ReturnType<typeof mount>;

    // #endregion

    // #region Constructors

    static {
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

    public static render(tag: number, generation: number, payload: string, top: number, id: string): void {
        if (generation !== this.generation) {
            const page = InternalPageKind.all[tag];
            if (!page) throw new Error("Unavailable page.");
            this.generation = generation;
            if (this.view) void unmount(this.view);
            this.view =
                page === InternalPageKind.settings
                    ? mount(DesktopSettingsView, { target: document.body })
                    : mount(SetupPageView, { target: document.body, props: { page } });
        }
        this.view.source.render(payload, top, id, generation);
    }

    // #endregion
}
