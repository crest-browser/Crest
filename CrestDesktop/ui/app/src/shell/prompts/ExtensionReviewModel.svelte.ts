import { untrack } from "svelte";
import type { Attachment } from "svelte/attachments";

import type { Session } from "../../boot";
import { SpecialKey } from "../../core/SpecialKey";
import { extensions } from "../../extensions";
import type { QuestionButton } from "../questions/QuestionButton";
import type { ExtensionInstallReview } from "./ExtensionInstallReview";
import { WindowPrompts } from "./WindowPrompts.svelte";

/**
 * The window's install review as it shows, as the Mac's
 * `BrowserChromeWebStoreInstallView` presents one: the review the core lists
 * first, drawn whole once the core has described it; Add Extension, which
 * takes no press until the consent has shown for the arming delay, so a
 * click meant for something else doesn't land on it; the access shown, and
 * the Spaces for copies hidden, until the person turns them; the download's
 * progress as the engine reports it; Escape pressing the button that answers
 * it; and, once the review leaves the window's queue however it ends, the
 * window's extension store let go of it, which restates the listing's button.
 */
export class ExtensionReviewModel {
    // #region Static Variables

    /** How long, in milliseconds, a consent shows before Add Extension takes a press, as Windows' review always had. */
    private static readonly armingDelay = 500;

    /**
     * What the review says about the package under its heading while it asks,
     * which Windows has always shown there. The Mac names the store here,
     * which the core leaves out on purpose; this stays until the owner
     * decides what the core says in its place.
     */
    public static readonly verifiedPackage = "Verified Chrome Web Store package";

    // #endregion

    // #region Variables

    private readonly session: Session;
    /** The install whose review the window showed last, which the store is let go of once it leaves. */
    private shownInstall: string | null;
    private armedFor = $state<string | null>(null);
    private downloaded = $state<number | null>(null);
    private artwork = $state.raw<string | null>(null);

    /** Whether the access the package asks for is shown. */
    public accessOpen = $state(true);

    /** Whether the Spaces a copy may go to are shown. */
    public copiesOpen = $state(false);

    /** The review the window shows now, or null. */
    public get review(): ExtensionInstallReview | null {
        return WindowPrompts.of(this.session)?.review ?? null;
    }

    /** The package's own artwork as an address while its consent shows, or null where it has none. */
    public get icon(): string | null {
        return this.artwork;
    }

    /** How much of the package has arrived, from 0 through 1, while it downloads, or null. */
    public get progress(): number | null {
        const review = this.review;
        return review?.isPreparing ? this.downloaded : null;
    }

    // #endregion

    // #region Constructors

    /** The review shown in the window open over `session`. */
    public constructor(session: Session) {
        this.session = session;
        this.shownInstall = null;
        $effect(() => this.arm(this.review?.consent?.promptId ?? null));
        $effect(() => this.draw(this.review?.consent?.promptId ?? null));
        $effect(() => this.follow(this.review?.key ?? null));
        $effect(() => extensions.subscribe(() => this.readProgress()));
    }

    // #endregion

    // #region Actions - Answering

    /** Whether `button` of `review` takes a press now. */
    public accepts(review: ExtensionInstallReview, button: QuestionButton): boolean {
        if (WindowPrompts.of(this.session)?.isAnswering(review.key)) return false;
        return !button.isDefault || !review.consent || this.armedFor === review.consent.promptId;
    }

    /** The person pressed `button` of `review`. */
    public press(review: ExtensionInstallReview, button: QuestionButton): void {
        if (this.accepts(review, button)) button.press();
    }

    /** Return and Escape press the buttons marked for them on this review. */
    public keyDown(event: KeyboardEvent, review: ExtensionInstallReview): void {
        const escapes = SpecialKey.escape.matches(event);
        if (!escapes && !SpecialKey.returnKey.matches(event)) return;
        event.preventDefault();
        event.stopPropagation();
        if (event.repeat || event.isComposing) return;
        const button = review.buttons.find((candidate) => (escapes ? candidate.answersEscape : candidate.isDefault));
        if (button) this.press(review, button);
    }

    // #endregion

    // #region Actions - Presentation

    /** Turns the access the package asks for into view or out of it. */
    public toggleAccess(): void {
        this.accessOpen = !this.accessOpen;
    }

    /** Turns the Spaces a copy may go to into view or out of it. */
    public toggleCopies(): void {
        this.copiesOpen = !this.copiesOpen;
    }

    /** The name of the Space `spaceId` names, as the person wrote it. */
    public spaceName(spaceId: string): string {
        const workspace = this.session.core.state.workspaces.get(this.session.workspaceId);
        return workspace?.spaces.get(spaceId)?.settings.name ?? "";
    }

    /** The review takes the keyboard as it comes, never on Add Extension, so Escape reaches it. */
    public hold(): Attachment<HTMLElement> {
        return (element) => {
            element.focus({ preventScroll: true });
        };
    }

    // #endregion

    // #region Actions - Following

    /** Arms Add Extension for the consent `promptId` names once it has shown for the arming delay. */
    private arm(promptId: string | null): (() => void) | undefined {
        this.armedFor = null;
        if (!promptId) return undefined;
        const timer = setTimeout(() => (this.armedFor = promptId), ExtensionReviewModel.armingDelay);
        return () => clearTimeout(timer);
    }

    /** Holds the artwork of the consent `promptId` names as an address for as long as that consent shows. */
    private draw(promptId: string | null): (() => void) | undefined {
        const bytes = untrack(() => this.review?.consent?.surface.icon ?? null);
        if (!promptId || !bytes?.length) return undefined;
        const address = URL.createObjectURL(new Blob([bytes as BlobPart], { type: "image/png" }));
        this.artwork = address;
        return () => {
            this.artwork = null;
            URL.revokeObjectURL(address);
        };
    }

    /** A review that left the window's queue lets the store go of its install. */
    private follow(installId: string | null): void {
        untrack(() => {
            const shown = this.shownInstall;
            this.shownInstall = installId;
            if (shown === null || shown === installId) return;
            this.accessOpen = true;
            this.copiesOpen = false;
            if (extensions.review?.installId === shown) extensions.dismiss(this.session);
        });
    }

    /** Takes the engine's report of how much of the shown install's package has arrived. */
    private readProgress(): void {
        const review = extensions.review;
        this.downloaded = review && review.installId === this.shownInstall ? review.downloaded : null;
    }

    // #endregion
}
