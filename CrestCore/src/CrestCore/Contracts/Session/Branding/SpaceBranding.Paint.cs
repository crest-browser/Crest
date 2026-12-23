namespace CrestCore.Contracts;

/// A Space's look as every window draws it: its wells, slots and crest entries as drawn fills, the
/// colors its sidebar paints, and the tone its text reads in over a light and a dark window.
public sealed partial record SpaceBranding {
    #region Variables

    /// The colors the sidebar paints, which its text reads over: a solid sidebar its Background and the
    /// colors its gradient runs into, a pattern every color and the colors each runs into, and a sidebar
    /// that draws its colors as one gradient those colors. The Accent, which only the crest and
    /// highlights wear on a solid sidebar, has no say.
    internal IReadOnlyList<BrandColor> PaintedColors {
        get {
            if (ThemeMode == SpaceThemeMode.Gradient) return Colors.Colors;
            return BannerPattern == SpaceBannerPattern.Solid
                ? BackgroundFill.Colors
                : [.. Enumerable.Range(0, Colors.Colors.Count).SelectMany(slot => SlotFill(slot).Colors)];
        }
    }

    /// The colors the sidebar's text lies over: those it paints, or Crest's indigo for a palette with none.
    private IReadOnlyList<BrandColor> TextGround => PaintedColors is { Count: > 0 } painted ? painted : [DefaultColor];

    #endregion

    #region Actions - Text

    /// The tone that reads best over the colors the sidebar paints, over a window whose own text reads
    /// `window`, unless the text color mode keeps one.
    internal SpaceTextTone TextTone(SpaceTextTone window) {
        ArgumentNullException.ThrowIfNull(window);
        return TextColorMode.Forced(window) ?? new ColorPalette(TextGround).TextTone(BannerStrength, ReadabilityFade, window);
    }

    #endregion

    #region Actions - Appearance

    /// This look in a dark window that dims Space colors <paramref name="dimming"/> of the way,
    /// from 0 to 1: each of its colors dimmed toward a charcoal tint of its hue, the readability fade
    /// eased out as far, and its text tone worked out from the dimmed colors, so a text color chosen for
    /// the bright look never reads dark on dark. With no dimming it is the look as chosen. As on the
    /// Mac, only the palette's colors dim, not the gradients they run into.
    internal SpaceBranding Appearing(double dimming) => dimming > 0
        ? this with {
            Colors = new([.. Colors.Colors.Select(color => color.Dimmed(dimming))]),
            ReadabilityFade = ReadabilityFade * (1 - dimming),
            TextColorMode = SpaceTextColorMode.Automatic
        }
        : this;

    #endregion

    #region Actions - Paint

    /// Everything a drawing of this look needs.
    internal SpacePaint Paint() => new(
        Wells: [.. SpaceWell.All.Select(well => well.Fill(this).Drawn())],
        Slots: [.. Enumerable.Range(0, Math.Max(Colors.Colors.Count, 1)).Select(slot => SlotFill(slot).Drawn())],
        CrestEntries: [.. Enumerable.Range(0, Crest.LayerColorCount(Colors)).Select(entry => CrestEntryFill(entry).Drawn())],
        SidebarColors: TextGround,
        Primary: PrimaryColor,
        ToneOverPrimary: PrimaryColor.TextTone,
        ToneInLightWindow: TextTone(SpaceTextTone.Dark),
        ToneInDarkWindow: TextTone(SpaceTextTone.Light),
        Charge: Crest.ResolvedCharge,
        Banner: [.. BannerSetting.All.Select(setting => setting.Over(this))]);

    /// This look with its paint.
    internal PaintedLook Painted() => new(this, Paint());

    #endregion
}
