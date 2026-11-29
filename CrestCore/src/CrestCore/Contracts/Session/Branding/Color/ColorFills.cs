namespace CrestCore.Contracts;

#region Fills

/// One stop of a drawn gradient: its color and where along the gradient it stands, from 0 to 1.
public sealed record DrawnStop(BrandColor Color, double Location);

/// <summary>A fill as every platform draws it: <see cref="Picked"/> as the person chose it, its color
/// halfway along, <see cref="Middle"/>, for a mark that wears one color, the tone that reads over its
/// first color, and what a well calls it. Each case carries what its renderer needs.</summary>
[ContractUnion(HasVisitor = true)]
public abstract record DrawnFill(ColorFill Picked, BrandColor Middle, SpaceTextTone TextTone, FillLabel Label);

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
/// sidebar's text over a window whose own text reads dark (light) and light (dark).</summary>
public sealed record SpacePaint(IReadOnlyList<DrawnFill> Wells, IReadOnlyList<DrawnFill> Slots,
    IReadOnlyList<DrawnFill> CrestEntries, BrandColor Primary, SpaceTextTone ToneOverPrimary,
    SpaceTextTone ToneInLightWindow, SpaceTextTone ToneInDarkWindow);

#endregion
