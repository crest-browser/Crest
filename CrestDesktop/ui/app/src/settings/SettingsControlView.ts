import type { Component } from "svelte";

import type { SettingsRow } from "@crest/contracts";

// #region Types

export interface PlacedSettingsRow {
    readonly row: SettingsRow;
}

type Footnote = () => string | null;

// #endregion

/** The group supplies the row. Check the remaining props against the component before erasing their type. */
export class SettingsControlView {
    // #region Variables

    public readonly component: Component<Record<string, unknown>>;
    public readonly props: Record<string, unknown>;
    public readonly footnote?: Footnote;
    public readonly isFramed: boolean;

    // #endregion

    // #region Constructors

    private constructor(component: unknown, props: Record<string, unknown>, isFramed: boolean, footnote?: Footnote) {
        this.component = component as Component<Record<string, unknown>>;
        this.props = props;
        this.footnote = footnote;
        this.isFramed = isFramed;
    }

    // #endregion

    // #region Actions - Making

    public static row<P extends PlacedSettingsRow>(
        component: Component<P>,
        props: Omit<P, keyof PlacedSettingsRow>,
        footnote?: Footnote,
    ): SettingsControlView {
        return new SettingsControlView(component, props, true, footnote);
    }

    public static unframed<P extends PlacedSettingsRow>(
        component: Component<P>,
        props: Omit<P, keyof PlacedSettingsRow>,
    ): SettingsControlView {
        return new SettingsControlView(component, props, false);
    }

    // #endregion
}
