import type { BrandColor } from "@crest/contracts";

/** BrandColor.indigo, the Mac's color for a palette with none. */
export const indigo: BrandColor = { red: 88 / 255, green: 86 / 255, blue: 214 / 255, alpha: 1 };

/** A brand color as CSS, at `opacity` times its own alpha. */
export function css(color: BrandColor, opacity = 1): string {
    const channel = (value: number) => Math.round(Math.min(1, Math.max(0, value)) * 255);
    return `rgb(${channel(color.red)} ${channel(color.green)} ${channel(color.blue)} / ${color.alpha * opacity})`;
}

/** The emoji a Space or tab symbol carries, if it is one rather than a symbol name. */
export function emojiOf(symbol: string): string | null {
    const prefix = "crest.emoji:";
    if (!symbol.startsWith(prefix)) return null;
    // The first character as a person sees it, which can be several code points.
    const [first] = new Intl.Segmenter(undefined, { granularity: "grapheme" }).segment(
        symbol.slice(prefix.length).trim(),
    );
    return first?.segment ?? null;
}
