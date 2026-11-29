using System.Text.Json;

namespace CrestCore.Generator;

/// Reads English plural variations from an Apple String Catalog (`.xcstrings`)
/// so TypeScript text decoders share the catalog's exact singular and plural
/// wording without duplicating English forms in C#.
internal sealed class StringCatalog {
    #region Static Variables

    /// CLDR plural categories in deterministic emission order.
    public static readonly IReadOnlyList<string> PluralCategories = ["zero", "one", "two", "few", "many", "other"];

    /// A catalog containing no plural variations.
    public static StringCatalog Empty { get; } = new(new Dictionary<string, IReadOnlyDictionary<string, string>>(StringComparer.Ordinal));

    #endregion

    #region Variables

    private readonly IReadOnlyDictionary<string, IReadOnlyDictionary<string, string>> englishPlurals;

    #endregion

    #region Constructors

    private StringCatalog(IReadOnlyDictionary<string, IReadOnlyDictionary<string, string>> englishPlurals) {
        this.englishPlurals = englishPlurals;
    }

    #endregion

    #region Actions - Loading

    /// Loads English plural variations from the `.xcstrings` file at `path`.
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

    /// Parses English plural variations from raw `.xcstrings` JSON text.
    public static StringCatalog Parse(string json) {
        ArgumentNullException.ThrowIfNull(json);
        using var document = JsonDocument.Parse(json);
        var plurals = new Dictionary<string, IReadOnlyDictionary<string, string>>(StringComparer.Ordinal);
        if (!document.RootElement.TryGetProperty("strings", out var strings) || strings.ValueKind != JsonValueKind.Object) {
            return new StringCatalog(plurals);
        }
        foreach (var entry in strings.EnumerateObject()) {
            if (!entry.Value.TryGetProperty("localizations", out var localizations) || localizations.ValueKind != JsonValueKind.Object) {
                continue;
            }
            if (!localizations.TryGetProperty("en", out var english) || english.ValueKind != JsonValueKind.Object) {
                continue;
            }
            if (ReadPluralForms(english) is { Count: > 0 } forms) {
                plurals[entry.Name] = forms;
            }
        }
        return new StringCatalog(plurals);
    }

    private static Dictionary<string, string>? ReadPluralForms(JsonElement english) {
        if (english.TryGetProperty("variations", out var variations)
            && variations.ValueKind == JsonValueKind.Object
            && variations.TryGetProperty("plural", out var plural)
            && plural.ValueKind == JsonValueKind.Object) {
            return ExtractCategoryValues(plural);
        }
        return ReadSubstitutionPlurals(english);
    }

    private static Dictionary<string, string>? ReadSubstitutionPlurals(JsonElement english) {
        if (!english.TryGetProperty("stringUnit", out var unit)
            || !unit.TryGetProperty("value", out var baseValueElement)
            || baseValueElement.ValueKind != JsonValueKind.String) {
            return null;
        }
        if (!english.TryGetProperty("substitutions", out var substitutions) || substitutions.ValueKind != JsonValueKind.Object) {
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
        if (!substitution.Value.TryGetProperty("variations", out var variations)
            || variations.ValueKind != JsonValueKind.Object
            || !variations.TryGetProperty("plural", out var plural)
            || plural.ValueKind != JsonValueKind.Object) {
            return null;
        }
        var raw = ExtractCategoryValues(plural);
        if (raw.Count == 0) {
            return null;
        }
        string baseTemplate = baseValueElement.GetString()!;
        string token = $"%{argNum}$#@{substitution.Name}@";
        if (!baseTemplate.Contains(token, StringComparison.Ordinal)) {
            return null;
        }
        string argPlaceholder = $"%{argNum}$lld";
        var expanded = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (var (category, value) in raw) {
            expanded[category] = baseTemplate.Replace(token, value.Replace("%arg", argPlaceholder, StringComparison.Ordinal), StringComparison.Ordinal);
        }
        return expanded;
    }

    private static Dictionary<string, string> ExtractCategoryValues(JsonElement plural) {
        var result = new Dictionary<string, string>(StringComparer.Ordinal);
        foreach (string category in PluralCategories) {
            if (!plural.TryGetProperty(category, out var form) || form.ValueKind != JsonValueKind.Object) {
                continue;
            }
            if (!form.TryGetProperty("stringUnit", out var unit) || unit.ValueKind != JsonValueKind.Object) {
                continue;
            }
            if (unit.TryGetProperty("value", out var value) && value.ValueKind == JsonValueKind.String) {
                result[category] = value.GetString()!;
            }
        }
        return result;
    }

    #endregion

    #region Actions - Lookup

    /// The English plural category map for `key`, or null when the catalog
    /// defines no plural variations for it.
    public IReadOnlyDictionary<string, string>? EnglishPlurals(string key) {
        ArgumentNullException.ThrowIfNull(key);
        return englishPlurals.TryGetValue(key, out var forms) ? forms : null;
    }

    #endregion
}
