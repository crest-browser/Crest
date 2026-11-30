import { mount } from "svelte";

import { DesignStylesheet } from "@crest/design";

import App from "./App.svelte";
import "./styles.css";

for (const [name, value] of Object.entries(DesignStylesheet.shared.variables()))
    document.documentElement.style.setProperty(name, value);

const root = document.getElementById("root");
if (root) mount(App, { target: root });
