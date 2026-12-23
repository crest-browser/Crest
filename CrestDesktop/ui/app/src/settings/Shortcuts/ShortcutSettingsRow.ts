import {
    type BrowserCommand,
    DevicePlatform,
    type FixedShortcutBinding,
    type KeyCap,
    type NumberedShortcuts,
    SettingsLabel,
    type ShortcutBinding,
    TextFormat,
} from "@crest/contracts";

import { CommandShortcutSubject } from "./CommandShortcutSubject";
import { NumberedShortcutSubject } from "./NumberedShortcutSubject";
import type { ShortcutSubject } from "./ShortcutSubject";

// #region Types

/** What a row shows, which each kind of row fills in from the core's answer. */
interface ShortcutRowContent {
    readonly id: string;
    readonly symbol: string;
    readonly title: string;
    readonly caps: readonly KeyCap[];
    readonly defaultCaps: readonly KeyCap[];
    readonly alternates?: readonly (readonly KeyCap[])[];
    readonly keepsRoomForAlternates?: boolean;
    readonly differs?: boolean;
    readonly isCustomized?: boolean;
    readonly foundBy?: string | null;
    readonly takenBy?: BrowserCommand | null;
    readonly subject: ShortcutSubject | null;
}

/** A card of rows: one section of commands, or the keys the system keeps. */
export interface ShortcutSettingsGroup {
    readonly id: string;
    readonly title: string;
    readonly rows: readonly ShortcutSettingsRow[];
}

// #endregion

/**
 * One row of the shortcut settings as it stands now, as the Mac's
 * `BrowserShortcutRow`: a command, every number of a target, or keys the
 * system keeps.
 */
export class ShortcutSettingsRow {
    // #region Variables

    public readonly id: string;
    public readonly symbol: string;
    public readonly title: string;
    public readonly caps: readonly KeyCap[];
    public readonly defaultCaps: readonly KeyCap[];
    /** The other keys that do the same while the row has its default ones. */
    public readonly alternates: readonly (readonly KeyCap[])[];
    /** Whether the row ever has such keys, so it keeps their room while it has none. */
    public readonly keepsRoomForAlternates: boolean;
    /** Whether the numbers have keys that are not one combination with each digit. */
    public readonly differs: boolean;
    public readonly isCustomized: boolean;
    /** What the row gives keys to, or null for keys nobody can change. */
    public readonly subject: ShortcutSubject | null;
    /** The word a search found the row by, where its title does not show why. */
    private readonly foundBy: string | null;
    /** The command the person gave the system's keys to, for a row that lost them. */
    private readonly takenBy: BrowserCommand | null;

    /** Whether the row says which keys it had: they are not the ones it has. */
    public get showsDefault(): boolean {
        return this.isCustomized && (this.differs || !ShortcutSettingsRow.sameCaps(this.caps, this.defaultCaps));
    }

    /** Whether it has keys to clear. */
    public get hasKeys(): boolean {
        return this.caps.length > 0 || this.differs;
    }

    /** Why a search found the row, or who has its keys now. */
    public get detail(): string | null {
        const format = TextFormat.shared;
        if (this.foundBy) return format.format(SettingsLabel.foundByWord.text, [this.foundBy]);
        return this.takenBy ? format.format(SettingsLabel.usedBy.text, [this.takenBy.title]) : null;
    }

    // #endregion

    // #region Constructors

    private constructor(content: ShortcutRowContent) {
        this.id = content.id;
        this.symbol = content.symbol;
        this.title = content.title;
        this.caps = content.caps;
        this.defaultCaps = content.defaultCaps;
        this.alternates = content.alternates ?? [];
        this.keepsRoomForAlternates = content.keepsRoomForAlternates ?? false;
        this.differs = content.differs ?? false;
        this.isCustomized = content.isCustomized ?? false;
        this.foundBy = content.foundBy ?? null;
        this.takenBy = content.takenBy ?? null;
        this.subject = content.subject;
    }

    // #endregion

    // #region Actions - Making

    /** The row of one command. */
    public static ofCommand(binding: ShortcutBinding, foundBy: string | null): ShortcutSettingsRow {
        const { command, caps, defaultCaps, isCustomized } = binding;
        return new ShortcutSettingsRow({
            id: command.name,
            symbol: command.symbol,
            title: command.title,
            caps,
            defaultCaps,
            alternates: binding.alternates.map((alternate) => alternate.caps),
            keepsRoomForAlternates: command.alternateShortcuts.some(
                (shortcut) => shortcut.platform === DevicePlatform.windows,
            ),
            isCustomized,
            foundBy,
            subject: new CommandShortcutSubject(command),
        });
    }

    /** The one row of every number of a target, with the `symbol` of its first. */
    public static ofNumbers(numbers: NumberedShortcuts, symbol: string, foundBy: string | null): ShortcutSettingsRow {
        const { target, caps, defaultCaps, differs, isCustomized } = numbers;
        return new ShortcutSettingsRow({
            id: target.name,
            symbol,
            title: target.title,
            caps,
            defaultCaps,
            differs,
            isCustomized,
            foundBy,
            subject: new NumberedShortcutSubject(target),
        });
    }

    /** The row of keys the system keeps. */
    public static ofFixed({ shortcut, caps, takenBy }: FixedShortcutBinding): ShortcutSettingsRow {
        const { name, symbol, title } = shortcut;
        return new ShortcutSettingsRow({ id: name, symbol, title, caps, defaultCaps: caps, takenBy, subject: null });
    }

    private static sameCaps(left: readonly KeyCap[], right: readonly KeyCap[]): boolean {
        return (
            left.length === right.length &&
            left.every((cap, index) => cap.text === right[index].text && cap.name === right[index].name)
        );
    }

    // #endregion
}
