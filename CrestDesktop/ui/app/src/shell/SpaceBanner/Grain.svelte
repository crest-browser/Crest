<script lang="ts">
    import { untrack } from "svelte";

    import { GrainTexture } from "./GrainTexture";

    /**
     * BrowserSpaceThemeTexture: the same grain the Mac lays over the banner, one
     * particle per 24 square points, light and dark in turn, from the same seed.
     */
    let { width, height, opacity }: { width: number; height: number; opacity: number } = $props();

    let canvas: HTMLCanvasElement;
    $effect(() => {
        const drawnWidth = width;
        const drawnHeight = height;
        untrack(() => {
            const element = canvas;
            const context = element?.getContext("2d");
            if (!element || !context) return;
            const scale = window.devicePixelRatio || 1;
            element.width = Math.round(drawnWidth * scale);
            element.height = Math.round(drawnHeight * scale);
            context.setTransform(scale, 0, 0, scale, 0, 0);
            context.clearRect(0, 0, drawnWidth, drawnHeight);
            const samples = GrainTexture.samples;
            const count = Math.min(samples.length, Math.max(800, Math.floor((drawnWidth * drawnHeight) / 24)));
            for (const [light, fill] of [
                [true, "rgb(255 255 255 / 0.46)"],
                [false, "rgb(0 0 0 / 0.38)"],
            ] as const) {
                context.fillStyle = fill;
                context.beginPath();
                for (let index = light ? 0 : 1; index < count; index += 2) {
                    const [x, y, diameter] = samples[index];
                    const radius = diameter / 2;
                    context.moveTo(x * drawnWidth + diameter, y * drawnHeight + radius);
                    context.arc(x * drawnWidth + radius, y * drawnHeight + radius, radius, 0, Math.PI * 2);
                }
                context.fill();
            }
        });
    });
</script>

<canvas bind:this={canvas} class="space-banner-grain" style:width="{width}px" style:height="{height}px" style:opacity
></canvas>
