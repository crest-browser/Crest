import type { Component } from "svelte";

import { type LayoutPiece, type LayoutPieceRoleVisitor, visitLayoutPieceRole } from "@crest/contracts";

import type { LayoutPieceProps } from "./LayoutPieceProps";
import ActionsPiece from "./Pieces/ActionsPiece.svelte";
import AddressPiece from "./Pieces/AddressPiece.svelte";
import AppMenuPiece from "./Pieces/AppMenuPiece.svelte";
import ExtensionsPiece from "./Pieces/ExtensionsPiece.svelte";
import SpaceSwitcherPiece from "./Pieces/SpaceSwitcherPiece.svelte";
import TabsPiece from "./Pieces/TabsPiece.svelte";
import WidgetsPiece from "./Pieces/WidgetsPiece.svelte";

/** Names the component that draws each role of a piece, as the Mac's `BrowserLayoutComponentRegistry`. */
export class LayoutPieceRegistry implements LayoutPieceRoleVisitor<Component<LayoutPieceProps> | null> {
    // #region Variables

    private readonly piece: LayoutPiece;

    // #endregion

    // #region Constructors

    private constructor(piece: LayoutPiece) {
        this.piece = piece;
    }

    // #endregion

    // #region Actions - Drawing

    /** What draws `piece`, or null for one that is only room. */
    public static of(piece: LayoutPiece): Component<LayoutPieceProps> | null {
        return visitLayoutPieceRole(piece.kind.role, new LayoutPieceRegistry(piece));
    }

    /** The Mac's window buttons, which stand in the window's corner here, outside its pieces. */
    public windowControls(): null {
        return null;
    }

    /** The buttons the piece holds, or the window's application menu, the one control that holds none. */
    public command(): Component<LayoutPieceProps> {
        return this.piece.actions ? ActionsPiece : AppMenuPiece;
    }

    public addressField(): Component<LayoutPieceProps> {
        return AddressPiece;
    }

    /** The pinned tabs, which lead the Space's tabs wherever those stand, so they draw none of their own. */
    public pinnedTiles(): null {
        return null;
    }

    public pinnedCells(): Component<LayoutPieceProps> {
        return ExtensionsPiece;
    }

    public tabList(): Component<LayoutPieceProps> {
        return TabsPiece;
    }

    public spaceSwitcher(): Component<LayoutPieceProps> {
        return SpaceSwitcherPiece;
    }

    /** The shown Space alone, which the switcher stands for until the interface draws a list of every Space. */
    public spaceSelector(): Component<LayoutPieceProps> {
        return SpaceSwitcherPiece;
    }

    public widgetDeck(): Component<LayoutPieceProps> {
        return WidgetsPiece;
    }

    public emptyRoom(): null {
        return null;
    }

    // #endregion
}
