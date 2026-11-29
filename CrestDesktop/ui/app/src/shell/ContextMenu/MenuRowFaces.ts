import type { MenuActionRow, MenuSubmenuRow, MenuToggleRow } from "@crest/contracts";

// What the row components draw of the rows that can be chosen: a core row
// is handed whole, in its exact type, and a row `showContextMenu` still
// builds is handed the same parts. What choosing a row does is its line's,
// never its component's, so neither needs the row's choice.

/** What draws of a `MenuActionRow`. */
export type ActionRowFace = Pick<MenuActionRow, "title" | "icon" | "isEnabled" | "keys">;

/** What draws of a `MenuToggleRow`. */
export type ToggleRowFace = Pick<MenuToggleRow, "title" | "icon" | "isEnabled" | "isChecked" | "keys">;

/** What draws of a `MenuSubmenuRow`. */
export type SubmenuRowFace = Pick<MenuSubmenuRow, "title" | "icon" | "isEnabled">;
