import { mount } from "svelte";

import { cssVariables } from "@crest/design";

import App from "./App.svelte";
import "./styles.css";

for (const [name, value] of Object.entries(cssVariables())) document.documentElement.style.setProperty(name, value);

const root = document.getElementById("root");
if (root) mount(App, { target: root });
