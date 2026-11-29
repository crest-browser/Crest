<script lang="ts">
    import { untrack } from "svelte";

    import { SpaceIconStyle } from "@crest/contracts";

    import type { Session } from "../../boot";
    import ColorPopoverContent from "../../settings/ColorPopover.svelte";
    import { Group, Row } from "../../settings/controls";
    import { ColorWell, IconPicker, PalettePicker } from "../../settings/SpaceAppearance";
    import type { EditedFill } from "../../settings/SpaceAppearance/EditedFill";
    import { SetupLookEditor } from "../../settings/SpaceAppearance/SetupLookEditor.svelte";
    import { Popover } from "../../shell/pickers";
    import { useSetupSpace } from "../use-setup-space.svelte";

    /**
     * BrowserSetupSpacePage: a draft Space's name, its two colors and the
     * palettes, and its icon. Your Space edits the first Space; a Space's own
     * page under Spaces edits that one, titled with its name as it is typed.
     */
    let { session, spaceId, title }: { session: Session; spaceId: string | null; title: string | null } = $props();

    // svelte-ignore state_referenced_locally
    const setup = useSetupSpace(session, () => spaceId);
    const { space, customization, customize, error } = $derived(setup.current);
    const editor = new SetupLookEditor(
        untrack(() => session),
        setup,
    );
    let well = $state.raw<{ fill: EditedFill; anchor: DOMRect; element: HTMLElement } | null>(null);
    const flush: { current: (() => void) | null } = { current: null };
    const nameId = $props.id();

    const closeWell = () => {
        flush.current?.();
        well = null;
    };
    const toggle = (fill: EditedFill, element: HTMLElement) => {
        if (well?.element === element) {
            closeWell();
            return;
        }
        if (well) closeWell();
        well = { fill, anchor: element.getBoundingClientRect(), element };
    };
</script>

{#if !space || !customization}
    <div class="setup-page-content"><p class="setup-unavailable">No Space to Edit</p></div>
{:else}
    <div class="setup-page-content">
        <h2 class="setup-page-heading">{title ?? (customization.name.trim() || "Untitled Space")}</h2>
        <div class="settings-group">
            <div class="settings-card">
                <Row title="Name" htmlFor={nameId}>
                    <input
                        id={nameId}
                        class="setup-name-field"
                        data-testid="setup-space-name"
                        value={customization.name}
                        placeholder="Name"
                        spellcheck={false}
                        oninput={(event) => {
                            const name = event.currentTarget.value;
                            customize((current) => ({ ...current, name }));
                        }}
                    />
                </Row>
            </div>
        </div>
        <Group title="Colors">
            <div class="setup-wells" data-testid="space-color-wells">
                {#each editor.wells as fill (fill)}
                    <span class="setup-well">
                        <ColorWell
                            title={fill.title}
                            fill={fill.drawn}
                            selected={well?.fill === fill}
                            onToggle={(element: HTMLElement) => toggle(fill, element)}
                        />
                        <span class="setup-well-title">{fill.title}</span>
                    </span>
                {/each}
            </div>
            <PalettePicker className="setup-palettes" {editor} />
        </Group>
        <section class="settings-group">
            <div class="settings-group-header"><h3>Icon</h3></div>
            <IconPicker
                {editor}
                symbol={customization.symbol}
                onWear={(symbol: string) => {
                    // A symbol and the icon style it needs go in one change, which the core takes whole.
                    customize((current) => ({
                        ...current,
                        symbol,
                        branding:
                            current.branding.iconStyle === SpaceIconStyle.simpleSymbol
                                ? current.branding
                                : {
                                      ...current.branding,
                                      iconStyle: SpaceIconStyle.simpleSymbol,
                                      hasCustomAppearance: true,
                                  },
                    }));
                }}
            />
        </section>
        {#if error}
            <p class="setup-error" role="alert">{error}</p>
        {/if}
        {#each well ? [well] : [] as shown (`${shown.fill.title}-${shown.anchor.x}-${shown.anchor.y}`)}
            {#if shown.fill.legacyFill}
                <Popover
                    anchor={shown.anchor}
                    label={shown.fill.title}
                    edge="bottom"
                    ignore={shown.element}
                    className="color-popover"
                    onClose={closeWell}
                >
                    <ColorPopoverContent
                        fill={shown.fill.legacyFill}
                        {flush}
                        onCommit={(fill) => shown.fill.commitLegacy(fill)}
                        texture={shown.fill.legacyTexture}
                    />
                </Popover>
            {/if}
        {/each}
    </div>
{/if}
