<script lang="ts">
    import { CrestMarkDrawing } from "./CrestMarkDrawing";

    /**
     * Crest's mark, as the Mac's CrestStartPageMark draws it: the Crest banner
     * cut from paper three times and stacked on an ink tile, butter in front,
     * coral behind it and sky at the back, under a rim one device pixel wide.
     * Large, each banner casts a soft shadow on the one behind; small, the mark
     * is flat and the front two banners carry an ink keyline instead. Depth
     * comes from the layers, never from gloss. Drawn on the mark's 64-point grid.
     */
    let { size, className }: { size: number; className?: string } = $props();

    const id = $props.id();
    const drawing = new CrestMarkDrawing(id, () => size);
</script>

<svg class={className} width={size} height={size} viewBox={CrestMarkDrawing.viewBox} aria-hidden="true">
    {#if !drawing.isFlat}
        <defs>
            {#each CrestMarkDrawing.layers as layer (layer.id)}
                <filter id={drawing.filterId(layer)} x="-30%" y="-30%" width="160%" height="170%">
                    <feDropShadow
                        dx="0"
                        dy={layer.shadowOffset}
                        stdDeviation={layer.shadowRadius / 2}
                        flood-color={CrestMarkDrawing.metrics.shadow}
                        flood-opacity={layer.shadowOpacity}
                    />
                </filter>
            {/each}
        </defs>
    {/if}
    <rect
        width={CrestMarkDrawing.metrics.grid}
        height={CrestMarkDrawing.metrics.grid}
        rx={CrestMarkDrawing.metrics.cornerRadius}
        fill={CrestMarkDrawing.inkFill}
    />
    {#each CrestMarkDrawing.layers as layer (layer.id)}
        <g transform={`translate(0 ${layer.drop})`}>
            {#if drawing.isFlat && layer.keyline}
                <path
                    d={CrestMarkDrawing.bannerPath}
                    fill="none"
                    stroke={CrestMarkDrawing.inkFill}
                    stroke-width={CrestMarkDrawing.metrics.keylineWidth}
                    stroke-linejoin="round"
                />
            {/if}
            <path d={CrestMarkDrawing.bannerPath} fill={layer.fill} filter={drawing.filterUrl(layer)} />
        </g>
    {/each}
    <rect
        x={drawing.rim / 2}
        y={drawing.rim / 2}
        width={drawing.rimSize}
        height={drawing.rimSize}
        rx={drawing.rimRadius}
        fill="none"
        stroke="white"
        stroke-opacity={CrestMarkDrawing.metrics.borderOpacity}
        stroke-width={drawing.rim}
    />
</svg>
