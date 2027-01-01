import { mount } from "svelte";

import { DesignStylesheet } from "@crest/design";

import HomePageView from "./HomePageView.svelte";
import SearchPageView from "./SearchPageView.svelte";
import "../styles.css";
import "../capsule-buttons.css";
import "../settings/settings.css";
import "../accessibility.css";

// #region Types

enum DocumentPage {
    search = "search",
    home = "home",
}

// #endregion

/** Entry point for the isolated page host. */
export default class CrestPages {
    // #region Actions - Presenting

    public static mount(page: DocumentPage): void {
        DesignStylesheet.shared.install();
        const scheme = matchMedia("(prefers-color-scheme: dark)");
        const apply = (): void => {
            document.documentElement.dataset.appearance = scheme.matches ? "dark" : "light";
        };
        apply();
        scheme.addEventListener("change", apply);
        mount(page === DocumentPage.home ? HomePageView : SearchPageView, { target: document.body });
    }

    // #endregion
}
