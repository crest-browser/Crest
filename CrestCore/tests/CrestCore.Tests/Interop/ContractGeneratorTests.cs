using CrestCore.Contracts;
using CrestCore.Generator;
using CrestCore.Native;
using CrestCore.Tests.GeneratorFixtures;

using Xunit;

namespace CrestCore.Tests;

/// Generator contract tests covering localized argument substitution, format
/// validation, performer/visitor emission, general text-resolving unions, and
/// unknown-tag failure paths.
public sealed class ContractGeneratorTests {
    #region Actions - Localized Substitution and Formats

    [Fact]
    public void TypeScriptSubstitutesLocalizedArgumentOnFixedSetMembers() {
        var schema = ContractSchema.Load(typeof(Intent).Assembly);
        string ts = TypeScriptEmitter.Emit(schema);

        Assert.Contains("const ShortcutCommand_SelectTab1: ShortcutCommand = Object.freeze(", ts, StringComparison.Ordinal);
        string selectTab1Line = ts.Split('\n').Single(line => line.StartsWith("const ShortcutCommand_SelectTab1:", StringComparison.Ordinal));
        Assert.Contains("title: \"Select Tab 1\"", selectTab1Line, StringComparison.Ordinal);
        Assert.DoesNotContain("%lld", selectTab1Line, StringComparison.Ordinal);

        string selectSpace9Line = ts.Split('\n').Single(line => line.StartsWith("const ShortcutCommand_SelectSpace9:", StringComparison.Ordinal));
        Assert.Contains("title: \"Select Space 9\"", selectSpace9Line, StringComparison.Ordinal);

        // IsFormat members keep their placeholder intact.
        string arcSourceLine = ts.Split('\n').Single(line => line.StartsWith("const ImportSource_Arc:", StringComparison.Ordinal));
        Assert.Contains("numberedSpaceName: \"Imported Arc Space %lld\"", arcSourceLine, StringComparison.Ordinal);
    }

    [Theory]
    [InlineData(typeof(DuplicateCountSet))]
    [InlineData(typeof(DuplicateTextSet))]
    [InlineData(typeof(MixedPlaceholderSet))]
    [InlineData(typeof(PlainWithCountPlaceholderSet))]
    [InlineData(typeof(IsFormatMissingPlaceholderSet))]
    [InlineData(typeof(IsFormatWithTextPlaceholderSet))]
    [InlineData(typeof(ConflictingFlagsSet))]
    public void LocalizedFormatValidationRejectsInvalidPlaceholderShapes(Type invalidSet) {
        Assert.Throws<ContractSchemaException>(() => ContractSchema.Load([invalidSet]));
    }

    [Theory]
    [InlineData(typeof(PlainOnCountOnlyTitle), typeof(BadPlainCase))]
    [InlineData(typeof(CountOnPlainOnlyTitle), typeof(BadCountCase))]
    [InlineData(typeof(NamedOnPlainOnlyTitle), typeof(BadNamedCase))]
    [InlineData(typeof(UnsupportedShapeTitle), typeof(BadShapeCase))]
    [InlineData(typeof(TextAndVisitorTitle), typeof(TextAndVisitorCase))]
    public void TextUnionSchemaValidationRejectsMismatchedCaseShapes(Type root, Type member) {
        Assert.Throws<ContractSchemaException>(() => ContractSchema.Load([root, member]));
    }

    [Fact]
    public void PlatformSentMessageCannotHoldATextResolvingUnion() {
        Assert.Throws<ContractSchemaException>(() => ContractSchema.Load([
            typeof(SettingsHeading),
            typeof(SettingsPlainHeading),
            typeof(SentTextIntent)
        ]));
    }

    #endregion

    #region Actions - Performers and Visitors

    [Fact]
    public void PerformerAndVisitorEmitExhaustiveDispatchInSwiftAndTypeScript() {
        var schema = ContractSchema.Load([
            typeof(SampleAction),
            typeof(RunAlpha),
            typeof(RunBeta),
            typeof(SettingsHeading),
            typeof(SettingsPlainHeading),
            typeof(SettingsCountHeading),
            typeof(SettingsNamedHeading),
            typeof(SettingsLiteralHeading),
            typeof(SettingsAlternateHeading),
            typeof(SettingsNode),
            typeof(SettingsEntry),
            typeof(SettingsDivider)
        ]);

        string swift = SwiftEmitter.EmitContracts(schema);
        string ts = TypeScriptEmitter.Emit(schema);

        // Swift performer: @MainActor protocol + exhaustive switch with no default.
        Assert.Contains("@MainActor\nprotocol SampleActionPerformer {\n", swift, StringComparison.Ordinal);
        Assert.Contains("    func runAlpha(_ value: RunAlpha)\n", swift, StringComparison.Ordinal);
        Assert.Contains("    func runBeta(_ value: RunBeta)\n", swift, StringComparison.Ordinal);
        string performMethod = Slice(swift, "@MainActor func perform(on performer: any SampleActionPerformer)", "\n}\n");
        Assert.Contains("case .runAlpha(let value): performer.runAlpha(value)", performMethod, StringComparison.Ordinal);
        Assert.Contains("case .runBeta(let value): performer.runBeta(value)", performMethod, StringComparison.Ordinal);
        Assert.DoesNotContain("default:", performMethod, StringComparison.Ordinal);

        // Swift visitor: generic @MainActor protocol + exhaustive switch with no default.
        Assert.Contains("@MainActor\nprotocol SettingsNodeVisitor<Result> {\n    associatedtype Result\n", swift, StringComparison.Ordinal);
        Assert.Contains("    func settingsDivider(_ value: SettingsDivider) -> Result\n", swift, StringComparison.Ordinal);
        Assert.Contains("    func settingsEntry(_ value: SettingsEntry) -> Result\n", swift, StringComparison.Ordinal);
        string visitMethod = Slice(swift, "@MainActor func visit<V: SettingsNodeVisitor>(with visitor: V) -> V.Result", "\n}\n");
        Assert.Contains("case .settingsDivider(let value): visitor.settingsDivider(value)", visitMethod, StringComparison.Ordinal);
        Assert.Contains("case .settingsEntry(let value): visitor.settingsEntry(value)", visitMethod, StringComparison.Ordinal);
        Assert.DoesNotContain("default:", visitMethod, StringComparison.Ordinal);

        // TypeScript performer: interface + frozen typed table + throwing forwarder.
        Assert.Contains("export interface SampleActionPerformer {\n", ts, StringComparison.Ordinal);
        Assert.Contains("    runAlpha(value: RunAlpha): void;\n", ts, StringComparison.Ordinal);
        Assert.Contains("    runBeta(value: RunBeta): void;\n", ts, StringComparison.Ordinal);
        Assert.Contains("[K in SampleAction[\"$kind\"]]: (performer: SampleActionPerformer, value: Extract<SampleAction, { $kind: K }>) => void;", ts, StringComparison.Ordinal);
        Assert.Contains("export function performSampleAction(value: SampleAction, performer: SampleActionPerformer): void", ts, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`Unknown SampleAction kind:", ts, StringComparison.Ordinal);

        // TypeScript visitor: generic interface + frozen typed table + throwing forwarder.
        Assert.Contains("export interface SettingsNodeVisitor<T> {\n", ts, StringComparison.Ordinal);
        Assert.Contains("    settingsDivider(value: SettingsDivider): T;\n", ts, StringComparison.Ordinal);
        Assert.Contains("    settingsEntry(value: SettingsEntry): T;\n", ts, StringComparison.Ordinal);
        Assert.Contains("[K in SettingsNode[\"$kind\"]]: <T>(visitor: SettingsNodeVisitor<T>, value: Extract<SettingsNode, { $kind: K }>) => T;", ts, StringComparison.Ordinal);
        Assert.Contains("export function visitSettingsNode<T>(value: SettingsNode, visitor: SettingsNodeVisitor<T>): T", ts, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`Unknown SettingsNode kind:", ts, StringComparison.Ordinal);
    }

    #endregion

    #region Actions - Text Resolution

    [Fact]
    public void TextResolutionWorksGenericallyForAnUnrelatedUnionInSwiftAndTypeScript() {
        var schema = ContractSchema.Load([
            typeof(SettingsHeading),
            typeof(SettingsAlternateHeading),
            typeof(SettingsCountHeading),
            typeof(SettingsLiteralHeading),
            typeof(SettingsNamedHeading),
            typeof(SettingsPlainHeading),
            typeof(SettingsNode),
            typeof(SettingsEntry),
            typeof(SettingsDivider)
        ]);

        string swiftContracts = SwiftEmitter.EmitContracts(schema);
        string swiftCodec = SwiftEmitter.EmitCodec(schema);
        string ts = TypeScriptEmitter.Emit(schema);

        // Swift contracts: fields typed as String; no union enum or case structs emitted.
        Assert.Contains("struct SettingsEntry: Equatable, Sendable {\n    let heading: String\n}", swiftContracts, StringComparison.Ordinal);
        Assert.DoesNotContain("enum SettingsHeading", swiftContracts, StringComparison.Ordinal);
        Assert.DoesNotContain("struct SettingsPlainHeading", swiftContracts, StringComparison.Ordinal);

        // Swift codec: CoreCodec decoder + String(localized:) literals with comments + throwing defaults.
        string swiftDecoder = Slice(swiftCodec, "static func decodeSettingsHeading(from reader: inout WireReader)", "\n    }\n");
        Assert.Contains("return String(localized: value.shortHeading ?? value.fullHeading)", swiftDecoder, StringComparison.Ordinal);
        Assert.Contains("return try value.localizedHeading(count: count)", swiftDecoder, StringComparison.Ordinal);
        Assert.Contains("return try reader.readString()", swiftDecoder, StringComparison.Ordinal);
        Assert.Contains("return try value.localizedHeading(argument: argument)", swiftDecoder, StringComparison.Ordinal);
        Assert.Contains("return try SettingsLabel(from: &reader).localizedPlainHeading()", swiftDecoder, StringComparison.Ordinal);
        Assert.Contains("throw WireError.malformed(\"Unknown SettingsHeading tag \\(tag)\")", swiftDecoder, StringComparison.Ordinal);

        Assert.Contains("String(localized: \"General\", comment: \"Heading for general settings.\")", swiftCodec, StringComparison.Ordinal);
        Assert.Contains("String(localized: \"\\(count) items\")", swiftCodec, StringComparison.Ordinal);
        Assert.Contains("String(localized: \"Settings for \\(argument)\")", swiftCodec, StringComparison.Ordinal);
        Assert.Contains("throw WireError.malformed(\"SettingsLabel \\(name) has no plain heading\")", swiftCodec, StringComparison.Ordinal);
        Assert.Contains("throw WireError.malformed(\"SettingsLabel \\(name) does not take a count\")", swiftCodec, StringComparison.Ordinal);
        Assert.Contains("throw WireError.malformed(\"SettingsLabel \\(name) does not take a text argument\")", swiftCodec, StringComparison.Ordinal);

        // Receive-only records and unions omit Swift encode(into:).
        string settingsEntryCodec = Slice(swiftCodec, "extension SettingsEntry {", "\n}\n");
        Assert.DoesNotContain("func encode(into", settingsEntryCodec, StringComparison.Ordinal);

        // TypeScript: fields typed as string; readSettingsHeading throws on mismatch or unknown tag.
        Assert.Contains("export interface SettingsEntry {\n    readonly $kind: \"SettingsEntry\";\n    readonly heading: string;\n}", ts, StringComparison.Ordinal);
        Assert.DoesNotContain("export type SettingsHeading", ts, StringComparison.Ordinal);
        Assert.DoesNotContain("export interface SettingsPlainHeading", ts, StringComparison.Ordinal);
        Assert.DoesNotContain("export function writeSettingsEntry", ts, StringComparison.Ordinal);
        Assert.DoesNotContain("export function writeSettingsNode", ts, StringComparison.Ordinal);

        string tsDecoder = Slice(ts, "export function readSettingsHeading(reader: WireReader): string", "\n}\n");
        Assert.Contains("return value.shortHeading ?? value.fullHeading;", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`SettingsLabel ${value.name} does not take a count.`);", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("return value.heading.replace(\"%lld\", () => count.toLocaleString());", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`SettingsLabel ${value.name} does not take a text argument.`);", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("return value.heading.replace(\"%@\", () => argument);", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`SettingsLabel ${value.name} has no plain heading.`);", tsDecoder, StringComparison.Ordinal);
        Assert.Contains("throw new Error(`Unknown SettingsHeading tag ${tag}.`);", tsDecoder, StringComparison.Ordinal);
    }

    #endregion

    #region Actions - Unknown Tags and Wire Round-Trips

    [Fact]
    public void UnknownUnionTagThrowsInCoreCodecAndEmittedDecoders() {
        var unknownTag = AppClient.Encode(writer => writer.WriteTag(999));

        Assert.Throws<WireFormatException>(() => ContractCodec.ReadPlatformAction(new WireReader(unknownTag)));
        Assert.Throws<WireFormatException>(() => ContractCodec.ReadMenuRow(new WireReader(unknownTag)));
        Assert.Throws<WireFormatException>(() => ContractCodec.ReadMenuIcon(new WireReader(unknownTag)));
        Assert.Throws<WireFormatException>(() => ContractCodec.ReadMenuTitle(new WireReader(unknownTag)));
        Assert.Throws<WireFormatException>(() => ContractCodec.ReadMenuChoice(new WireReader(unknownTag)));

        // Round-trip representative base records through the generated C# codec.
        var inspector = new ShowWebInspectorPanel(Guid.NewGuid(), InspectorPanel.Network);
        var inspectorBytes = AppClient.Encode(writer => ContractCodec.WritePlatformAction(writer, inspector));
        var inspectorReader = new WireReader(inspectorBytes);
        Assert.Equal(inspector, ContractCodec.ReadPlatformAction(inspectorReader));
        inspectorReader.EnsureEnd();

        var noteRow = new MenuNoteRow(MenuLabel.TabsSelected.WithCount(3), new SymbolMenuIcon("checkmark.circle.fill"));
        var rowBytes = AppClient.Encode(writer => ContractCodec.WriteMenuRow(writer, noteRow));
        var rowReader = new WireReader(rowBytes);
        Assert.Equal(noteRow, ContractCodec.ReadMenuRow(rowReader));
        rowReader.EnsureEnd();

        // Generated Swift and TypeScript decoders throw on unknown tags.
        var schema = ContractSchema.Load(typeof(Intent).Assembly);
        string swiftCodec = SwiftEmitter.EmitCodec(schema);
        string ts = TypeScriptEmitter.Emit(schema);
        foreach (string root in new[] { "PlatformAction", "MenuRow", "MenuIcon", "MenuTitle", "MenuChoice" }) {
            Assert.Contains($"throw WireError.malformed(\"Unknown {root} tag \\(tag)\")", swiftCodec, StringComparison.Ordinal);
            Assert.Contains($"throw new Error(`Unknown {root} tag ${{tag}}.`);", ts, StringComparison.Ordinal);
        }
    }

    #endregion

    #region Actions - Extraction

    private static string Slice(string source, string startMarker, string endMarker) {
        int start = source.IndexOf(startMarker, StringComparison.Ordinal);
        Assert.True(start >= 0, $"Missing marker: {startMarker}");
        int end = source.IndexOf(endMarker, start, StringComparison.Ordinal);
        Assert.True(end >= 0, $"Missing end marker after {startMarker}: {endMarker}");
        return source[start..(end + endMarker.Length)];
    }

    #endregion
}
