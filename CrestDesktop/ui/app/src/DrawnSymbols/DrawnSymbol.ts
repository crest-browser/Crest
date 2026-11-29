import type { Attachment } from "svelte/attachments";

// #region Types

/** One shape of a drawn symbol: the SVG element it is, and its attributes, in the order the element takes them. */
interface DrawnShape {
    readonly tag: string;
    readonly attributes: Readonly<Record<string, string>>;
}

// #endregion

/**
 * The SF Symbols the interface draws to their own shapes, where an outline
 * icon would read as another symbol: the solid locks, and Site Controls'
 * sliders with their hollow knobs, each filling a 12-point square scaled to
 * the symbol's point size. `SymbolIcon` draws one of these for its name, on
 * an `<svg>` that wears the symbol's `attributes` and takes its shapes from
 * `draw`, and the icon `symbols` maps for any other name.
 */
export class DrawnSymbol {
    // #region Static Variables

    private static readonly namespace = "http://www.w3.org/2000/svg";

    public static readonly lockFill = new DrawnSymbol("lock.fill", {}, [
        {
            tag: "path",
            attributes: {
                d: "M3.72 5V3.15a2.28 2.28 0 0 1 4.56 0V5",
                fill: "none",
                stroke: "currentColor",
                "stroke-width": "1.25",
            },
        },
        {
            tag: "rect",
            attributes: { x: "1.75", y: "4.95", width: "8.5", height: "6.8", rx: "1.25", fill: "currentColor" },
        },
    ]);

    public static readonly lockOpenFill = new DrawnSymbol("lock.open.fill", {}, [
        {
            tag: "path",
            attributes: {
                d: "M6.95 5V3.15a2.28 2.28 0 0 1 4.56 0v1.1",
                fill: "none",
                stroke: "currentColor",
                "stroke-width": "1.25",
                "stroke-linecap": "round",
            },
        },
        {
            tag: "rect",
            attributes: { x: "0.5", y: "4.95", width: "8.5", height: "6.8", rx: "1.25", fill: "currentColor" },
        },
    ]);

    public static readonly sliders = new DrawnSymbol(
        "slider.horizontal.3",
        { fill: "none", stroke: "currentColor", "stroke-width": "1", "stroke-linecap": "round" },
        [
            {
                tag: "path",
                attributes: { d: "M0.5 2.25H6M9.5 2.25H11.5M0.5 5.75H1.5M5 5.75H11.5M0.5 9.5H6M9.5 9.5H11.5" },
            },
            { tag: "circle", attributes: { cx: "7.75", cy: "2.25", r: "1.25" } },
            { tag: "circle", attributes: { cx: "3.25", cy: "5.75", r: "1.25" } },
            { tag: "circle", attributes: { cx: "7.75", cy: "9.5", r: "1.25" } },
        ],
    );

    public static readonly all: readonly DrawnSymbol[] = [
        DrawnSymbol.lockFill,
        DrawnSymbol.lockOpenFill,
        DrawnSymbol.sliders,
    ];

    // #endregion

    // #region Variables

    /** The SF Symbol's name, as the core's data names it. */
    public readonly name: string;

    /** What the symbol's `<svg>` wears beyond its frame, such as the sliders' stroke. */
    public readonly attributes: Readonly<Record<string, string>>;

    private readonly shapes: readonly DrawnShape[];

    /** Draws the symbol's shapes into its `<svg>`, and takes them away again. */
    public readonly draw: Attachment<SVGSVGElement>;

    // #endregion

    // #region Constructors

    private constructor(name: string, attributes: Readonly<Record<string, string>>, shapes: readonly DrawnShape[]) {
        this.name = name;
        this.attributes = attributes;
        this.shapes = shapes;
        this.draw = (svg): (() => void) => this.drawInto(svg);
    }

    // #endregion

    // #region Actions - Drawing

    /** The drawn symbol named `name`, or null for a name the interface draws from its icons. */
    public static named(name: string | null | undefined): DrawnSymbol | null {
        return DrawnSymbol.all.find((symbol) => symbol.name === name) ?? null;
    }

    /** Puts the symbol's shapes in `svg`, answering what takes them out. */
    private drawInto(svg: SVGSVGElement): () => void {
        const drawn = this.shapes.map((shape) => {
            const element = document.createElementNS(DrawnSymbol.namespace, shape.tag);
            for (const [name, value] of Object.entries(shape.attributes)) element.setAttribute(name, value);
            svg.append(element);
            return element;
        });
        return (): void => {
            for (const element of drawn) element.remove();
        };
    }

    // #endregion
}
