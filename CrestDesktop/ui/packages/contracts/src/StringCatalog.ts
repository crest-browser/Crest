import { type PluralForms, TextFormat } from "./TextFormat";

// #region Types

interface Translation {
    readonly strings: Readonly<Record<string, string>>;
    readonly plurals: Readonly<Record<string, PluralForms>>;
}

interface Language {
    readonly rtl: boolean;
    readonly load: () => Translation;
}

// #endregion

/** Select one catalog before the contract's fixed sets are constructed. */
export class StringCatalog {
    // #region Variables

    private readonly translation: Translation | undefined;
    private readonly language: string;
    private readonly rtl: boolean;

    // #endregion

    // #region Constructors

    public constructor(languages: Readonly<Record<string, Language>>) {
        const language = globalThis.document?.documentElement?.lang;
        const requested = language ? [language] : (globalThis.navigator?.languages ?? []);
        const supported = new Set(["en", ...Object.keys(languages)]);
        this.language =
            requested.flatMap((tag) => [tag, tag.split("-")[0] ?? tag]).find((tag) => supported.has(tag)) ?? "en";
        this.rtl = languages[this.language]?.rtl ?? false;
        this.translation = languages[this.language]?.load();
    }

    // #endregion

    // #region Actions - Presentation

    public apply(root: HTMLElement): void {
        root.lang = this.language;
        root.dir = this.rtl ? "rtl" : "ltr";
    }

    public text(key: string, count?: number): string {
        if (count !== undefined) return TextFormat.shared.plural(this.forms(key, { other: key }), count, [count]);
        return this.translationFor(key) ?? key;
    }

    public forms(key: string, fallback: PluralForms): PluralForms {
        const forms = this.translation?.plurals[key];
        if (forms) return { ...forms, locale: this.language };
        const other = this.translationFor(key);
        return other ? { other, locale: this.language } : fallback;
    }

    private translationFor(key: string): string | undefined {
        const words = this.translation?.strings;
        return words && Object.hasOwn(words, key) ? words[key] : undefined;
    }

    // #endregion
}
