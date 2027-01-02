import { untrack } from "svelte";
import type { Attachment } from "svelte/attachments";
import { SvelteMap } from "svelte/reactivity";

import {
    DesignSpacing,
    LayoutForm,
    type LayoutMeasure,
    type LayoutPiece,
    type LayoutRow,
    type LayoutRowPlacement,
    PlaceRow,
} from "@crest/contracts";
import { glyphs } from "@crest/design";

import { FrameAnswer } from "../../core/FrameAnswer.svelte";
import { LayoutButtonRun } from "./LayoutButtonRun.svelte";
import { LayoutItems } from "./LayoutItems";
import type { LayoutPieces } from "./LayoutPieces.svelte";
import { PieceFlyout } from "./PieceFlyout.svelte";

// #region Types

/** The row whose pieces fold, and what they draw through. */
export interface LayoutRowSource {
    readonly row: LayoutRow;
    readonly pieces: LayoutPieces;
}

// #endregion

/**
 * What a row too narrow for its pieces folds into its More button, which the
 * core chooses as the Mac's `BrowserLayoutRowFit` asks it to, and the popover
 * that shows those pieces. The rest share the row's room by the style sheet.
 */
export class LayoutRowFolds {
    // #region Variables

    private readonly source: LayoutRowSource;
    private readonly answer: FrameAnswer<PlaceRow>;
    public readonly run: LayoutButtonRun;
    private latest: PlaceRow | null = null;

    /** How wide each piece last drew in the row, by its identity: nothing for one with nothing to show. */
    private readonly drawn = new SvelteMap<string, number>();

    private readonly observed = new WeakMap<Element, string>();
    private readonly observer = new ResizeObserver((changes) => {
        for (const { target } of changes) {
            const id = this.observed.get(target);
            if (id && target instanceof HTMLElement) this.drawn.set(id, target.offsetWidth);
        }
    });

    /** How wide the row stands. */
    public width = $state(0);

    /** The popover that opens from the More button. */
    public readonly flyout: PieceFlyout;

    /** The row's pieces, in order. */
    private readonly all: readonly LayoutPiece[] = $derived.by(() => LayoutItems.pieces(this.source.row.items));

    private readonly measures = $derived.by(() => this.all.map((piece) => this.measureOf(piece)));

    private readonly foldedIds: ReadonlySet<string> = $derived.by(
        () => new Set(this.answer.current?.spots.flatMap((spot) => (spot.isFolded ? spot.componentId : []))),
    );

    /** The pieces that stand in the row. */
    public readonly shown: readonly LayoutPiece[] = $derived.by(() =>
        this.all.filter((piece) => !this.foldedIds.has(piece.id)),
    );

    /** The folded pieces the popover shows: those with something to do there. */
    public readonly folded: readonly LayoutPiece[] = $derived.by(() => this.answer.current?.more ?? []);

    // #endregion

    // #region Constructors

    public constructor(source: LayoutRowSource) {
        this.source = source;
        this.flyout = new PieceFlyout(() => source.pieces.space.id);
        this.answer = new FrameAnswer(source.pieces.session, () => this.latest, LayoutRowFolds.holds);
        const row = this;
        this.run = new LayoutButtonRun({
            get all() {
                return row.all;
            },
            get pieces() {
                return source.pieces;
            },
        });
        $effect(() => {
            this.latest = this.question();
            untrack(() => this.answer.ask());
        });
        $effect(() => {
            const all = this.all;
            // Keep the last width of a folded piece until it leaves the row.
            untrack(() => {
                for (const id of this.drawn.keys()) {
                    if (!all.some((piece) => piece.id === id)) this.drawn.delete(id);
                }
            });
        });
        $effect(() => () => {
            this.answer.end();
            this.observer.disconnect();
        });
    }

    // #endregion

    // #region Actions - Folding

    private question(): PlaceRow | null {
        const { row, pieces } = this.source;
        const { described, placement } = pieces.layout;
        if (this.width <= 0 || !described || !placement) return null;
        return PlaceRow({
            row,
            width: this.width,
            gap: DesignSpacing.small.points,
            folds: true,
            moreWidth: glyphs.toolbar.size,
            keptInView: described.keptInView,
            measures: this.measures,
            hiddenButtons: this.run.hidden,
            keepsInReach: false,
        });
    }

    /** How narrow `piece` may draw and how wide it stands, by the core's sizes, or as it draws where they leave it open. */
    private measureOf(piece: LayoutPiece): LayoutMeasure {
        const sizing = this.source.pieces.sizing(piece, LayoutForm.row);
        const drawn = this.drawn.get(piece.id);
        const isEmpty = drawn === 0 && !piece.kind.role.isEmptyRoom;
        if (isEmpty) return { componentId: piece.id, least: 0, full: 0, grows: false, whole: 0 };
        const natural = sizing?.growsAcross ? 0 : (drawn ?? 0);
        const full = sizing?.fixedWidth ?? natural;
        const least = sizing?.leastWidth ?? full;
        return {
            componentId: piece.id,
            least,
            full: Math.max(least, full),
            grows: sizing?.growsAcross ?? false,
            whole: 0,
        };
    }

    /** Reads how wide `piece` draws while it stands in the row. */
    public measuring(piece: LayoutPiece): Attachment<HTMLElement> {
        return (element) => {
            this.observed.set(element, piece.id);
            this.observer.observe(element);
            return () => {
                this.observer.unobserve(element);
                this.observed.delete(element);
            };
        };
    }

    private static holds(placement: LayoutRowPlacement, asked: PlaceRow, next: PlaceRow): boolean {
        if (
            asked.row !== next.row ||
            asked.keptInView !== next.keptInView ||
            asked.hiddenButtons !== next.hiddenButtons
        )
            return false;
        if (
            asked.width !== next.width &&
            (next.width <= placement.hold.leastWidth || next.width >= placement.hold.mostWidth)
        )
            return false;
        return (
            asked.measures === next.measures ||
            (asked.measures.length === next.measures.length &&
                next.measures.every(({ least, full, grows }, index) => {
                    const kept = asked.measures[index];
                    return kept?.least === least && kept.full === full && kept.grows === grows;
                }))
        );
    }

    // #endregion
}
