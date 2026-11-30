import { LinkPreferencesModel } from "./LinkPreferencesModel.svelte";
import { SettingsIntent } from "./SettingsIntent";

/** The Settings view's existing edit entry point. */
export const send = SettingsIntent.fromSession;

/** The existing link preference binding for Peek. */
export const useLinkPreferences = LinkPreferencesModel.fromSession;
