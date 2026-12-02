import { type CrestFinish, CrestMeasure, type DrawnFill, type SpaceBranding, type SpacePaint } from "@crest/contracts";

import { BrandColorStyle } from "../../appearance/BrandColorStyle";
import type { FillDefinitionView } from "../FillDefinitionView";
import { SvgFillPaint } from "../SvgFillPaint";
import { CrestChargeDrawing } from "./CrestChargeDrawing";
import type { CrestChargePieces } from "./CrestChargeGlyph";
import { CrestDivisionPath } from "./CrestDivisionPath";
import { CrestOrdinaryPath } from "./CrestOrdinaryPath";
import { CrestPlatePath } from "./CrestPlatePath";
import { CrestTrimDrawing, type CrestTrimPieces } from "./CrestTrimDrawing";
import { UnitPath } from "./UnitPath";
import type { PathShape, Rect } from "./UnitPathCommand";

// #region Types

/** The SVG paints assigned to each crest layer. */
export interface CrestLayerPaints {
    readonly backplate: string;
    readonly secondary: string;
    readonly ordinary: string;
    readonly edge: string;
    readonly trim: string;
    readonly symbol: string;
}

/** One gradient stop of a crest finish. */
export interface FinishStop {
    readonly color: string;
    readonly opacity: number;
    readonly offset: number;
}

/** The finish's linear gradient across the plate. */
export interface FinishShape {
    readonly id: string;
    readonly start: { readonly x: number; readonly y: number };
    readonly end: { readonly x: number; readonly y: number };
    readonly stops: readonly FinishStop[];
}

// #endregion

/**
 * What `SpaceCrestIcon` draws, worked out from a Space's crest, its paint and a
 * size, as the Mac's `BrowserSpaceCrestIcon`: each layer's paint and the
 * gradients they name, the plate's outline, field division, finish, band, edge,
 * outline, border and charge figures, all read from core set data or computed
 * through the core's generated visitors.
 */
export class CrestDrawing {
    // #region Static Variables

    private static readonly emptyDefinitions: readonly FillDefinitionView[] = [];

    // #endregion

    // #region Variables

    /** The gradients the layers' paints name, in the order the layers first use them. */
    public readonly definitions: readonly FillDefinitionView[];
    public readonly plate: Rect;
    public readonly plateSide: number;
    public readonly plateD: string;
    public readonly clip: string;
    public readonly depth: string | undefined;
    public readonly hasPlate: boolean;
    public readonly layers: CrestLayerPaints;
    public readonly division: string;
    public readonly finish: FinishShape | null;
    public readonly ordinary: PathShape | null;
    public readonly trim: CrestTrimPieces;
    /** The raised figure's shadow on its flat field, or nothing. */
    public readonly figureDepth: string | undefined;
    public readonly figures: CrestChargePieces;
    public readonly showsEdge: boolean;
    public readonly edgeStrokeWidth: number;
    public readonly showsOutline: boolean;
    public readonly outlineStrokeWidth: number;

    // #endregion

    // #region Constructors

    public constructor(branding: SpaceBranding, fills: SpacePaint, size: number, id: string) {
        const crest = branding.crest;
        const plateSide = size * CrestMeasure.plateFraction * crest.plateScale;
        const plate: Rect = {
            x: (size - plateSide) / 2,
            y: (size - plateSide) / 2,
            width: plateSide,
            height: plateSide,
        };
        const definitions: FillDefinitionView[] = [];
        const paints: (string | undefined)[] = [];
        const backplate = this.layerPaint(fills, crest.backplateColorIndex, id, plate, paints, definitions);
        const secondary = this.layerPaint(fills, crest.secondaryFieldColorIndex, id, plate, paints, definitions);
        const ordinary = this.layerPaint(fills, crest.ordinaryColorIndex, id, plate, paints, definitions);
        const edge = this.layerPaint(fills, crest.edgeColorIndex, id, plate, paints, definitions);
        const trim = this.layerPaint(fills, crest.trimColorIndex, id, plate, paints, definitions);
        const symbol = this.layerPaint(fills, crest.symbolColorIndex, id, plate, paints, definitions);
        const layers: CrestLayerPaints = { backplate, secondary, ordinary, edge, trim, symbol };
        const symbolColor = BrandColorStyle.css(this.entryFill(fills, crest.symbolColorIndex).middle);
        const plateD = new CrestPlatePath(plate, crest.sealTeeth).of(crest.backplate);
        const shadow = crest.depth.shadow;
        const dropShadow = shadow
            ? `drop-shadow(0 ${this.shadowPx(size * shadow.dropFraction, shadow.liftsFigureOnly)}px ${this.shadowPx(size * shadow.blurFraction, shadow.liftsFigureOnly)}px rgb(${shadow.red} ${shadow.green} ${shadow.blue} / ${shadow.opacity}))`
            : undefined;

        this.definitions = definitions.length > 0 ? definitions : CrestDrawing.emptyDefinitions;
        this.plate = plate;
        this.plateSide = plateSide;
        this.plateD = plateD;
        this.clip = `crest-plate-${id}`;
        this.depth = shadow && !shadow.liftsFigureOnly ? dropShadow : undefined;
        this.figureDepth = shadow && shadow.liftsFigureOnly ? dropShadow : undefined;
        this.hasPlate = crest.backplate.hasPlate;
        this.layers = layers;
        this.division = new CrestDivisionPath(crest.divisionCount, plate).of(crest.fieldDivision);
        this.finish = this.finishShape(crest.finish, crest.sheenAngle, plate, id);
        this.ordinary = new CrestOrdinaryPath(crest.ordinaryWidth, plate, plateD, layers.ordinary).of(crest.ordinary);
        this.trim = new CrestTrimDrawing(
            crest.trimWeight,
            crest.trimDetail,
            crest.backplate,
            plate,
            layers.trim,
            size,
        ).of(crest.trim);
        this.figures = new CrestChargeDrawing(
            fills.charge,
            crest.chargeScale,
            crest.chargeOffset,
            crest.chargeWeight,
            layers.symbol,
            symbolColor,
            size,
            id,
        ).arranged(crest.chargeLayout);
        this.showsEdge = crest.edgeWidth > 0;
        this.edgeStrokeWidth = Math.max(
            CrestMeasure.minimumEdgeWidth,
            plateSide * CrestMeasure.edgeWidthFraction * crest.edgeWidth,
        );
        this.showsOutline = crest.showsOutline;
        this.outlineStrokeWidth = Math.max(CrestMeasure.minimumOutlineWidth, size * CrestMeasure.outlineWidthFraction);
    }

    // #endregion

    // #region Actions - Painting

    private entryFill(fills: SpacePaint, index: number): DrawnFill {
        return fills.crestEntries[Math.max(0, index)] ?? fills.crestEntries[0];
    }

    private layerPaint(
        fills: SpacePaint,
        index: number,
        id: string,
        plate: Rect,
        paints: (string | undefined)[],
        definitions: FillDefinitionView[],
    ): string {
        const entry = Math.max(0, index);
        const existing = paints[entry];
        if (existing !== undefined) return existing;
        const painted = new SvgFillPaint(this.entryFill(fills, entry), `crest-${id}-fill-${entry}`, plate);
        if (painted.definition) definitions.push(painted.definition);
        paints[entry] = painted.paint;
        return painted.paint;
    }

    private shadowPx(value: number, rounded: boolean): number {
        return rounded ? UnitPath.format(value) : value;
    }

    private finishShape(finish: CrestFinish, angle: number, plate: Rect, id: string): FinishShape | null {
        if (finish.stops.length === 0) return null;
        const gradient = `crest-finish-${id}`;
        const stops: FinishStop[] = finish.stops.map((stop) => ({
            color: stop.isHighlight ? "white" : "black",
            opacity: stop.opacity,
            offset: stop.offset,
        }));
        if (finish.hasAngle) {
            const radians = (angle * Math.PI) / 180;
            const dx = Math.cos(radians) * 0.5;
            const dy = Math.sin(radians) * 0.5;
            return {
                id: gradient,
                start: { x: plate.x + (0.5 - dx) * plate.width, y: plate.y + (0.5 - dy) * plate.height },
                end: { x: plate.x + (0.5 + dx) * plate.width, y: plate.y + (0.5 + dy) * plate.height },
                stops,
            };
        }
        return {
            id: gradient,
            start: { x: plate.x + plate.width / 2, y: plate.y },
            end: { x: plate.x + plate.width / 2, y: plate.y + plate.height },
            stops,
        };
    }

    // #endregion
}
