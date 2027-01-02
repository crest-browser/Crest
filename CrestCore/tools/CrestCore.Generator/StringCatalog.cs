using System.Text.Json;

namespace CrestCore.Generator;

internal sealed record CatalogPlurals(IReadOnlyDictionary<string, string> Forms, int Argument);

internal sealed record CatalogLanguage {
    public SortedDictionary<string, string> Strings { get; } = new(StringComparer.Ordinal);
    public SortedDictionary<string, IReadOnlyDictionary<string, string>> Plurals { get; } = new(StringComparer.Ordinal);
}

/// Reads the same translated labels and plural forms as the Apple apps.
internal sealed class StringCatalog {
    #region Static Variables

    /// CLDR plural categories in deterministic emission order.
    public static readonly IReadOnlyList<string> PluralCategories = ["zero", "one", "two", "few", "many", "other"];

    /// A catalog containing no plural variations.
    public static StringCatalog Empty { get; } = new();

    #endregion

    #region Variables

    private readonly Dictionary<string, CatalogPlurals> englishPlurals = new(StringComparer.Ordinal);
    internal SortedDictionary<string, CatalogLanguage> Languages { get; } = new(StringComparer.Ordinal);

    #endregion

    #region Actions - Loading

    /// Loads translations and plural forms from the `.xcstrings` file at `path`.
    public static StringCatalog Load(string path) {
        ArgumentException.ThrowIfNullOrWhiteSpace(path);
        if (!File.Exists(path)) {
            throw new ContractSchemaException($"String catalog not found: {path}.");
        }
        try {
            return Parse(File.ReadAllText(path));
        } catch (JsonException error) {
            throw new ContractSchemaException($"String catalog {path} is not valid JSON: {error.Message}");
        }
    }

    /// Parses translations and plural forms from raw `.xcstrings` JSON text.
    public static StringCatalog Parse(string json) {
        ArgumentNullException.ThrowIfNull(json);
        using var document = JsonDocument.Parse(json);
        var catalog = new StringCatalog();
        if (!document.RootElement.TryGetProperty("strings", out var strings) || strings.ValueKind != JsonValueKind.Object) {
            return catalog;
        }
        foreach (var entry in strings.EnumerateObject()) {
            if (!entry.Value.TryGetProperty("localizations", out var localizations) || localizations.ValueKind != JsonValueKind.Object) {
                continue;
            }
            foreach (var locale in localizations.EnumerateObject()) {
                if (locale.Value.ValueKind != JsonValueKind.Object) continue;
                bool source = locale.NameEquals("en");
                var forms = ReadPluralForms(locale.Value, source);
                if (source) {
                    if (forms is { Forms.Count: > 0 }) catalog.englishPlurals[entry.Name] = forms;
                    continue;
                }
                if (!catalog.Languages.TryGetValue(locale.Name, out var language))
                    catalog.Languages[locale.Name] = language = new();
                if (forms?.Forms.ContainsKey("other") == true) language.Plurals[entry.Name] = forms.Forms;
                else if (!locale.Value.TryGetProperty("substitutions", out _) && ReadText(locale.Value, source) is { } text)
                    language.Strings[entry.Name] = text;
            }
        }
        return catalog;
    }

    private static string? ReadText(JsonElement localization, bool source) =>
        localization.TryGetProperty("stringUnit", out var unit) && unit.ValueKind == JsonValueKind.Object
        && (source || (unit.TryGetProperty("state", out var state) && state.ValueEquals("translated")))
        && unit.TryGetProperty("value", out var value) && value.ValueKind == JsonValueKind.String
        && value.GetString() is { Length: > 0 } text ? text : null;

    private static CatalogPlurals? ReadPluralForms(JsonElement localization, bool source) {
        if (ExtractCategoryValues(localization, source) is { Count: > 0 } direct)
            return new CatalogPlurals(direct, Argument: 1);
        if (ReadText(localization, source) is not { } baseTemplate) return null;
        if (!localization.TryGetProperty("substitutions", out var substitutions) || substitutions.ValueKind != JsonValueKind.Object) {
            return null;
        }
        var items = substitutions.EnumerateObject().ToList();
        if (items.Count != 1) {
            return null;
        }
        var substitution = items[0];
        if (!substitution.Value.TryGetProperty("argNum", out var argNumElement)
            || argNumElement.ValueKind != JsonValueKind.Number
            || !argNumElement.TryGetInt32(out int argNum)) {
            return null;
        }
        if (!substitution.Value.TryGetProperty("formatSpecifier", out var specifier)
            || specifier.ValueKind != JsonValueKind.String
            || specifier.GetString() != "lld") {
            return null;
        }
        if (ExtractCategoryValues(substitution.Value, source) is not { Count: > 0 } raw) return null;
        string token = $"%{argNum}$#@{substitution.Name}@";
        if (!baseTemplate.Contains(token, StringComparison.Ordinal)) {
            return null;
        }
        string argPlaceholder = $"%{argNum}$lld";
        var expanded = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var (category, value) in raw) {
            expanded[category] = baseTemplate.Replace(token, value.Replace("%arg", argPlaceholder, StringComparison.Ordinal), StringComparison.Ordinal);
        }
        return new CatalogPlurals(expanded, argNum);
    }

    private static Dictionary<string, string>? ExtractCategoryValues(JsonElement localization, bool source) {
        if (!localization.TryGetProperty("variations", out var variations) || variations.ValueKind != JsonValueKind.Object
            || !variations.TryGetProperty("plural", out var plural) || plural.ValueKind != JsonValueKind.Object) return null;
        var result = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (string category in PluralCategories) {
            if (!plural.TryGetProperty(category, out var form) || form.ValueKind != JsonValueKind.Object) {
                continue;
            }
            if (ReadText(form, source) is { } text) result[category] = text;
        }
        return result;
    }

    #endregion

    #region Actions - Lookup

    /// The English plural category map for `key`, or null when the catalog
    /// defines no plural variations for it.
    public IReadOnlyDictionary<string, string>? EnglishPlurals(string key) {
        ArgumentNullException.ThrowIfNull(key);
        return englishPlurals.GetValueOrDefault(key)?.Forms;
    }

    /// The one argument driving plural selection, or the first argument for
    /// a plain plural variation or a key without variants.
    public int EnglishPluralArgument(string key) => englishPlurals.GetValueOrDefault(key)?.Argument ?? 1;

    #endregion
}
