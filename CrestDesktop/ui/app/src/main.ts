import { mount } from "svelte";

import { Catalog } from "@crest/contracts";
import { ShellChannel } from "@crest/core-client";
import { DesignStylesheet } from "@crest/design";

import App from "./App.svelte";
import "./display-face.css";
import "./styles.css";
import "./capsule-buttons.css";
import "./accessibility.css";

if (ShellChannel.isAvailable()) {
    // Chromium offers touchpad pinches as Ctrl+wheel before scaling this WebUI.
    // Embedded pages receive their own events and decide how to handle them.
    window.addEventListener(
        "wheel",
        (event) => {
            if (event.ctrlKey) event.preventDefault();
        },
        { capture: true, passive: false },
    );
}

Catalog.apply(document.documentElement);
DesignStylesheet.shared.install();

const root = document.getElementById("root");
if (root) mount(App, { target: root });
