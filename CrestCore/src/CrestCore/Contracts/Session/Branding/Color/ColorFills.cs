namespace CrestCore.Contracts;

#region Fills

/// One stop of a drawn gradient: its color and where along the gradient it stands, from 0 to 1.
public sealed record DrawnStop(BrandColor Color, double Location);

/// <summary>A fill as every platform draws it: <see cref="Picked"/> as the person chose it, its color
/// halfway along, <see cref="Middle"/>, for a mark that wears one color, the tone that reads over its
/// first color, and what a well calls it. Each case carries what its renderer needs.</summary>
[ContractUnion(HasVisitor = true)]
public abstract record DrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label) {
    #region Variables

    /// The fill a color popover opens on to edit this one: `Picked`, with a gradient of another kind run
    /// straight, as the Mac's `CrestColorPopover` runs it.
    [Resolved]
    public ColorFill Straight => Picked.Straight;

    #endregion
}

/// One color.
public sealed record SolidDrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label)
    : DrawnFill(Picked, Middle, TextTone, Label);

/// <summary>A gradient along a line toward <see cref="Degrees"/>, 0 left to right and 90 top to bottom,
/// through <see cref="Stops"/>, which a renderer that blends neighbors in sRGB draws as the perceptual
/// gradient.</summary>
public sealed record LinearDrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label,
    IReadOnlyList<DrawnStop> Stops, double Degrees) : DrawnFill(Picked, Middle, TextTone, Label);

/// <summary>A gradient out from the middle through <see cref="Stops"/>, which a renderer that blends
/// neighbors in sRGB draws as the perceptual gradient.</summary>
public sealed record RadialDrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label,
    IReadOnlyList<DrawnStop> Stops) : DrawnFill(Picked, Middle, TextTone, Label);

/// <summary>A gradient round the middle from <see cref="Degrees"/> back to its first color, as
/// <see cref="ColorFill.SweepSamples"/> colors, one at the middle of each equal wedge.</summary>
public sealed record AngularDrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label,
    IReadOnlyList<BrandColor> Sweep, double Degrees) : DrawnFill(Picked, Middle, TextTone, Label);

#endregion

#region Paint

/// <summary>Everything a drawing of a Space needs, as the core works it out from the Space's look.
/// <see cref="Wells"/> are the Background, Accent and Pattern, by <see cref="SpaceWell.Slot"/>;
/// <see cref="Slots"/> are the palette's colors with the gradients they run into, which a sidebar
/// pattern draws; <see cref="CrestEntries"/> are the colors the crest's layer indices point into.
/// <see cref="Primary"/> is what selected tabs and the window's accent wear. The two tones are the
/// sidebar's text over a window whose own text reads dark (light) and light (dark). <see cref="Charge"/>
/// is the figure the crest draws: its own charge, or its heraldic symbol.</summary>
public sealed record SpacePaint(IReadOnlyList<DrawnFill> Wells, IReadOnlyList<DrawnFill> Slots,
    IReadOnlyList<DrawnFill> CrestEntries, BrandColor Primary, SpaceTextTone ToneOverPrimary,
    SpaceTextTone ToneInLightWindow, SpaceTextTone ToneInDarkWindow, CrestCharge Charge);

/// <summary>One color layer of a crest as the Studio's stage shows it: its drawn fill, whether the
/// look draws it, the step that enables it, its caption and its hint.</summary>
public sealed record CrestLayerPaint(CrestLayer Layer, DrawnFill Fill, bool IsDrawn, CrestStudioStep EnablingStep,
    StudioText Title, StudioText EnablingHint);

/// A house's tile in the template gallery: the house and its look's paint.
public sealed record HouseTilePaint(SpaceHouse House, SpacePaint Paint);

/// A palette's tile in the palette picker: the palette and its drawn Background and Accent fills.
public sealed record PaletteTilePaint(SpacePalette Palette, DrawnFill Background, DrawnFill Accent);

#endregion

#region Answers

/// <summary>What the appearance editor and Crest Studio show for a Space's look: which house, palette
/// and finish it wears, the starting look it resets to, whether its crest follows the Space's colors,
/// whether its sidebar draws a pattern, and each crest layer's swatch and captions.</summary>
/// `WornPattern` is the sidebar pattern its tile shows chosen. `Shapes`, `Fields`, `Bands`, `Borders` and
/// `Arrangements` are the parts Crest Studio's Shape, Field, Band and Border galleries and the Emblem's
/// Arrangement offer, in the Mac's order, each followed by the one the crest wears where it is another.
/// `StartingCharge` is the figure the starting look's crest draws, or null without a starting look.
public sealed record LookChoicesAnswer(SpaceHouse? WornHouse, SpacePalette? WornPalette, CrestFinishChoice? WornFinish,
    SpaceBranding? StartingLook, bool CrestFollowsSpace, bool ShowsPattern, IReadOnlyList<CrestLayerPaint> CrestLayers,
    SpaceBannerPattern WornPattern, IReadOnlyList<CrestBackplate> Shapes, IReadOnlyList<CrestFieldDivision> Fields,
    IReadOnlyList<CrestOrdinary> Bands, IReadOnlyList<CrestTrim> Borders, IReadOnlyList<CrestChargeLayout> Arrangements,
    CrestCharge? StartingCharge);

/// What every house and palette tile draws, in picker order.
public sealed record LookTilesAnswer(IReadOnlyList<HouseTilePaint> Houses, IReadOnlyList<PaletteTilePaint> Palettes);

/// One Space of a workspace as a dark window that dims Space colors draws it.
public sealed record DimmedSpace(Guid SpaceId, SpacePaint Paint);

/// <summary>Every Space of a workspace, in its order, as a dark window draws it with its colors
/// dimmed as far as this device asks, as the Mac's `SpaceBranding.shown`: with no dimming, each
/// Space's paint as chosen.</summary>
public sealed record DimmedSpacesAnswer(IReadOnlyList<DimmedSpace> Spaces);

/// <summary>The room setup's window sits in, as the Mac's `BrowserSetupPaperRoom`: the look's
/// Background softened toward parchment, which a light window draws, and toward slate, which a dark
/// one draws, each running along a line the way the Background does.</summary>
public sealed record SetupRoomPaint(DrawnFill OverParchment, DrawnFill OverSlate);

/// <summary>The colors a favicon is seen in, as the Mac's `BrowserFaviconPalette` with the site's
/// theme preferred: <see cref="Ring"/> is the color a pinned tab rings in, the page's theme color
/// when it is distinctive and otherwise the icon's own primary color, or none when neither is
/// known; <see cref="Prominent"/> are the icon's colors that each cover at least a tenth of it, the
/// one covering most first, which a pinned tab's plate reads, or none for an icon with nothing
/// drawn.</summary>
public sealed record FaviconPalette(TabIconAccent? Ring, IReadOnlyList<TabIconAccent> Prominent);

#endregion
