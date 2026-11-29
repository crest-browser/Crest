using CrestCore.Application;
using CrestCore.Contracts;

namespace CrestCore.Tests.GeneratorFixtures;

#region Unrelated text union, visitor, and performer fixtures

/// A second fixed set of labels unrelated to menus, exercising plain,
/// counted, and named formats with translator comments.
public sealed class SettingsLabel {
    #region Static Variables

    public static readonly SettingsLabel General = new("general", "General", "Heading for general settings.");
    public static readonly SettingsLabel ItemsCount = new("itemsCount", "%lld items");
    public static readonly SettingsLabel SectionNamed = new("sectionNamed", "Settings for %@");

    public static IReadOnlyList<SettingsLabel> All { get; } = [General, ItemsCount, SectionNamed];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(AllowsFormat = true)]
    public string Heading { get; }

    public string? HeadingComment { get; }

    #endregion

    #region Constructors

    private SettingsLabel(string name, string heading, string? headingComment = null) {
        Name = name;
        Heading = heading;
        HeadingComment = headingComment;
    }

    #endregion
}

/// A fixed set with two localized properties where the primary is nullable and
/// falls back to the secondary.
public sealed class AlternateLabel {
    #region Static Variables

    public static readonly AlternateLabel Short = new("short", "Short", "Long Form");
    public static readonly AlternateLabel LongOnly = new("longOnly", null, "Long Only");

    public static IReadOnlyList<AlternateLabel> All { get; } = [Short, LongOnly];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string? ShortHeading { get; }

    [Localized]
    public string FullHeading { get; }

    #endregion

    #region Constructors

    private AlternateLabel(string name, string? shortHeading, string fullHeading) {
        Name = name;
        ShortHeading = shortHeading;
        FullHeading = fullHeading;
    }

    #endregion
}

/// A second, unrelated text-resolving union that declares itself via
/// `[ContractUnion(ResolvesToText = true)]` without naming menu types.
[ContractUnion(ResolvesToText = true)]
public abstract record SettingsHeading;

[LocalizedSource(nameof(AlternateLabel.ShortHeading), Fallback = nameof(AlternateLabel.FullHeading))]
public sealed record SettingsAlternateHeading(AlternateLabel Label) : SettingsHeading;

public sealed record SettingsCountHeading(SettingsLabel Label, int Count) : SettingsHeading;

public sealed record SettingsLiteralHeading(string Text) : SettingsHeading;

public sealed record SettingsNamedHeading(SettingsLabel Label, string Name) : SettingsHeading;

public sealed record SettingsPlainHeading(SettingsLabel Label) : SettingsHeading;

/// A visitor union whose members carry the second text-resolving union.
[ContractUnion(HasVisitor = true)]
public abstract record SettingsNode;

public sealed record SettingsEntry(SettingsHeading Heading) : SettingsNode;

public sealed record SettingsDivider() : SettingsNode;

/// A performer union for emitter tests.
[ContractUnion(HasPerformer = true)]
public abstract record SampleAction;

public sealed record RunAlpha(int Value) : SampleAction;

public sealed record RunBeta(string Label) : SampleAction;

#endregion

#region Rejected format fixtures

public sealed class DuplicateCountSet {
    #region Static Variables

    public static readonly DuplicateCountSet Bad = new("bad", "%lld of %lld");
    public static IReadOnlyList<DuplicateCountSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private DuplicateCountSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class DuplicateTextSet {
    #region Static Variables

    public static readonly DuplicateTextSet Bad = new("bad", "%@ and %@");
    public static IReadOnlyList<DuplicateTextSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private DuplicateTextSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class MixedPlaceholderSet {
    #region Static Variables

    public static readonly MixedPlaceholderSet Bad = new("bad", "Move %lld to %@");
    public static IReadOnlyList<MixedPlaceholderSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private MixedPlaceholderSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class PlainWithCountPlaceholderSet {
    #region Static Variables

    public static readonly PlainWithCountPlaceholderSet Bad = new("bad", "Count %lld");
    public static IReadOnlyList<PlainWithCountPlaceholderSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Text { get; }

    #endregion

    #region Constructors

    private PlainWithCountPlaceholderSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class IsFormatMissingPlaceholderSet {
    #region Static Variables

    public static readonly IsFormatMissingPlaceholderSet Bad = new("bad", "No placeholder");
    public static IReadOnlyList<IsFormatMissingPlaceholderSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(IsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private IsFormatMissingPlaceholderSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class IsFormatWithTextPlaceholderSet {
    #region Static Variables

    public static readonly IsFormatWithTextPlaceholderSet Bad = new("bad", "Hello %@");
    public static IReadOnlyList<IsFormatWithTextPlaceholderSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(IsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private IsFormatWithTextPlaceholderSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class ConflictingFlagsSet {
    #region Static Variables

    public static readonly ConflictingFlagsSet Bad = new("bad", "Item %lld");
    public static IReadOnlyList<ConflictingFlagsSet> All { get; } = [Bad];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(IsFormat = true, AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private ConflictingFlagsSet(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

#endregion

#region Rejected text union fixtures

public sealed class CountOnlyLabel {
    #region Static Variables

    public static readonly CountOnlyLabel OnlyCount = new("onlyCount", "%lld tabs");
    public static IReadOnlyList<CountOnlyLabel> All { get; } = [OnlyCount];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized(IsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private CountOnlyLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

public sealed class PlainOnlyLabel {
    #region Static Variables

    public static readonly PlainOnlyLabel OnlyPlain = new("onlyPlain", "Plain");
    public static IReadOnlyList<PlainOnlyLabel> All { get; } = [OnlyPlain];

    #endregion

    #region Variables

    public string Name { get; }

    [Localized]
    public string Text { get; }

    #endregion

    #region Constructors

    private PlainOnlyLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion
}

[ContractUnion(ResolvesToText = true)]
public abstract record PlainOnCountOnlyTitle;

public sealed record BadPlainCase(CountOnlyLabel Label) : PlainOnCountOnlyTitle;

[ContractUnion(ResolvesToText = true)]
public abstract record CountOnPlainOnlyTitle;

public sealed record BadCountCase(PlainOnlyLabel Label, int Count) : CountOnPlainOnlyTitle;

[ContractUnion(ResolvesToText = true)]
public abstract record NamedOnPlainOnlyTitle;

public sealed record BadNamedCase(PlainOnlyLabel Label, string Argument) : NamedOnPlainOnlyTitle;

[ContractUnion(ResolvesToText = true)]
public abstract record UnsupportedShapeTitle;

public sealed record BadShapeCase(int First, int Second) : UnsupportedShapeTitle;

[ContractUnion(ResolvesToText = true, HasVisitor = true)]
public abstract record TextAndVisitorTitle;

public sealed record TextAndVisitorCase(string Text) : TextAndVisitorTitle;

public sealed record SentTextIntent(SettingsHeading Heading) : Intent {
    #region Actions - Routing

    internal override IReadOnlyList<Change> Route(CrestApp app) => throw new NotSupportedException();

    #endregion
}

#endregion
