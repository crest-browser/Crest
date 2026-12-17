using System.Text.Json;
using System.Text.Json.Nodes;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// This device's layout as the device store keeps it: one JSON document that
/// names every edge and piece kind by its name.
///
/// An item whose kind this build does not know is read as a kept item, and
/// the device holds what the store had for it (`KeptItems`) for as long as it
/// runs, so a layout it saves later gives the item back as it was, even after
/// another save left it out. An edge this build does not know, and every
/// member a later build added to the document, an edge, a row or a piece,
/// stays as the store held it. A layout that follows today's settings leaves
/// the stored edges alone, so a reset can be taken back.
///
/// A document of a later shape is read only as far as its schema and
/// revision, as read-only, so this build never writes over it. A document
/// that does not read, or a customized one this build finds broken, reads as
/// today's settings, and the next save keeps its bytes under `replaced`.
internal static class DeviceLayoutDocument {
    #region Static Variables

    private const string SchemaKey = "schema";
    private const string RevisionKey = "revision";
    private const string CustomizedKey = "customized";
    private const string RegionsKey = "regions";
    private const string EdgeKey = "edge";
    private const string ExtentKey = "extent";
    private const string AutoHidesKey = "autoHides";
    private const string ItemsKey = "items";
    private const string IdKey = "id";
    private const string KindKey = "kind";
    private const string UnitsKey = "units";
    private const string GrowsKey = "grows";
    private const string RowKey = "row";
    private const string ReplacedKey = "replaced";

    #endregion

    #region Actions - Reading

    /// The layout `document` holds, or null when there is none or it does not
    /// read. A customized layout this build finds broken reads as following
    /// today's settings, at its revision.
    public static DeviceLayout? Read(string? document) {
        if (document is null || Parse(document) is not { } value || Envelope(value) is not { } envelope) return null;
        if (envelope.IsReadOnly) return envelope;
        var layout = envelope with { Regions = Regions(value) };
        return layout.IsCustomized && layout.Problem() is not null ? layout with { IsCustomized = false } : layout;
    }

    /// What the store holds for every item of `document` this build does not
    /// know, by identity, so a later save can give each back as it was.
    public static IReadOnlyDictionary<Guid, string> KeptItems(string? document) {
        Dictionary<Guid, string> kept = [];
        if (document is null || Parse(document) is not { } value || Envelope(value) is not { IsReadOnly: false }) return kept;
        foreach (var region in KnownRegions(value))
            Visit(region.Value[ItemsKey], (id, item) => {
                if (item[RowKey] is null && LayoutPieceKind.Named(Text(item[KindKey])) is null) kept[id] = item.ToJsonString();
            });
        return kept;
    }

    /// The document's schema, revision and whether it is customized, with no
    /// regions, or null when they do not read. A later schema is read-only.
    private static DeviceLayout? Envelope(JsonObject value) {
        var schema = value[SchemaKey] is null ? DeviceLayout.CurrentSchema : Integer(value[SchemaKey]);
        if (schema is not ({ } shape and >= 1 and <= int.MaxValue)) return null;
        var revision = value[RevisionKey] is null ? 0 : Integer(value[RevisionKey]);
        if (revision is not ({ } count and >= 0)) return null;
        var isReadOnly = shape > DeviceLayout.CurrentSchema;
        return new((int)shape, count, Flag(value[CustomizedKey]) && !isReadOnly, isReadOnly, []);
    }

    private static List<LayoutRegion> Regions(JsonObject value) {
        List<LayoutRegion> regions = [];
        foreach (var (edge, region) in KnownRegions(value)) {
            var extent = Number(region[ExtentKey]) ?? 0;
            regions.Add(new(edge, double.IsFinite(extent) ? extent : 0, Flag(region[AutoHidesKey]), Items(region[ItemsKey])));
        }
        return regions;
    }

    private static List<LayoutItem> Items(JsonNode? node) {
        List<LayoutItem> items = [];
        if (node is not JsonArray array) return items;
        foreach (var entry in array)
            if (entry is JsonObject item && ItemFrom(item) is { } read) items.Add(read);
        return items;
    }

    private static LayoutItem? ItemFrom(JsonObject item) {
        if (!Guid.TryParse(Text(item[IdKey]), out var id)) return null;
        if (item[RowKey] is JsonArray) return new LayoutRow(id, Items(item[RowKey]));
        if (LayoutPieceKind.Named(Text(item[KindKey])) is not { } kind) return new LayoutKeptItem(id);
        var units = Integer(item[UnitsKey]) is { } count and >= 0 and <= int.MaxValue ? (int)count : 1;
        return new LayoutPiece(id, kind, units, Flag(item[GrowsKey]));
    }

    #endregion

    #region Actions - Writing

    /// `layout` as its one document, over `kept`, the document the store
    /// holds now. Each stored edge, row and piece `layout` still holds keeps
    /// what a later build added to it, a kept item is written as `keptItems`
    /// holds it, and edges this build does not know stay. A layout that
    /// follows today's settings changes only the schema, revision and flag.
    /// A document that does not read, or a broken customized one, is kept
    /// whole under `replaced`.
    public static string Write(DeviceLayout layout, IReadOnlyDictionary<Guid, string> keptItems, string? kept) {
        ArgumentNullException.ThrowIfNull(layout);
        ArgumentNullException.ThrowIfNull(keptItems);
        var document = Base(kept);
        document[SchemaKey] = layout.Schema;
        document[RevisionKey] = layout.Revision;
        document[CustomizedKey] = layout.IsCustomized;
        if (!layout.IsCustomized) return document.ToJsonString();

        Dictionary<LayoutEdge, JsonObject> storedRegions = [];
        Dictionary<Guid, JsonObject> storedItems = [];
        List<JsonObject> otherRegions = [];
        if (document[RegionsKey] is JsonArray stored)
            foreach (var node in stored) {
                if (node is not JsonObject region) continue;
                if (LayoutEdge.Named(Text(region[EdgeKey])) is not { } edge) otherRegions.Add((JsonObject)region.DeepClone());
                else if (storedRegions.TryAdd(edge, region)) Visit(region[ItemsKey], (id, item) => storedItems.TryAdd(id, item));
            }
        JsonArray regions = [];
        foreach (var region in layout.Regions) {
            var node = storedRegions.TryGetValue(region.Edge, out var was) ? (JsonObject)was.DeepClone() : [];
            node[EdgeKey] = region.Edge.Name;
            node[ExtentKey] = region.Extent;
            node[AutoHidesKey] = region.AutoHides;
            node[ItemsKey] = ItemNodes(region.Items, storedItems, keptItems);
            regions.Add((JsonNode)node);
        }
        foreach (var region in otherRegions) regions.Add((JsonNode)region);
        document[RegionsKey] = regions;
        return document.ToJsonString();
    }

    /// The document a save starts from: the one the store holds, or when it
    /// does not read or holds a broken customized layout, a new one that
    /// keeps its bytes.
    private static JsonObject Base(string? kept) {
        if (kept is null) return [];
        if (Parse(kept) is { } value && Read(kept) is { } read && read.IsCustomized == Customized(value)) return value;
        return new JsonObject { [ReplacedKey] = kept };
    }

    private static JsonArray ItemNodes(IReadOnlyList<LayoutItem> items, Dictionary<Guid, JsonObject> storedItems,
        IReadOnlyDictionary<Guid, string> keptItems) {
        JsonArray nodes = [];
        foreach (var item in items)
            if (ItemNode(item, storedItems, keptItems) is { } node) nodes.Add((JsonNode)node);
        return nodes;
    }

    /// One item's node: a piece or a row over the stored one of the same
    /// identity and kind, keeping what a later build added to it, or a kept
    /// item as the device holds it.
    private static JsonObject? ItemNode(LayoutItem item, Dictionary<Guid, JsonObject> storedItems,
        IReadOnlyDictionary<Guid, string> keptItems) => item switch {
            LayoutPiece piece => PieceNode(piece, storedItems),
            LayoutRow row => RowNode(row, storedItems, keptItems),
            _ => keptItems.TryGetValue(item.Id, out var payload) ? Parse(payload) : null
        };

    private static JsonObject PieceNode(LayoutPiece piece, Dictionary<Guid, JsonObject> storedItems) {
        var node = storedItems.TryGetValue(piece.Id, out var was) && was[RowKey] is null && Text(was[KindKey]) == piece.Kind.Name
            ? (JsonObject)was.DeepClone()
            : [];
        node[IdKey] = piece.Id.ToString();
        node[KindKey] = piece.Kind.Name;
        node[UnitsKey] = piece.Units;
        node[GrowsKey] = piece.Grows;
        return node;
    }

    private static JsonObject RowNode(LayoutRow row, Dictionary<Guid, JsonObject> storedItems, IReadOnlyDictionary<Guid, string> keptItems) {
        var node = storedItems.TryGetValue(row.Id, out var was) && was[RowKey] is JsonArray ? (JsonObject)was.DeepClone() : [];
        node[IdKey] = row.Id.ToString();
        node[RowKey] = ItemNodes(row.Items, storedItems, keptItems);
        return node;
    }

    #endregion

    #region Actions - Support

    /// The regions of `value` on edges this build knows, the first of each.
    private static IEnumerable<KeyValuePair<LayoutEdge, JsonObject>> KnownRegions(JsonObject value) {
        HashSet<LayoutEdge> seen = [];
        if (value[RegionsKey] is not JsonArray stored) yield break;
        foreach (var node in stored)
            if (node is JsonObject region && LayoutEdge.Named(Text(region[EdgeKey])) is { } edge && seen.Add(edge))
                yield return new(edge, region);
    }

    /// Calls `visit` with every item `node` holds, rows' items too, by identity.
    private static void Visit(JsonNode? node, Action<Guid, JsonObject> visit) {
        if (node is not JsonArray array) return;
        foreach (var entry in array) {
            if (entry is not JsonObject item || !Guid.TryParse(Text(item[IdKey]), out var id)) continue;
            visit(id, item);
            Visit(item[RowKey], visit);
        }
    }

    /// Whether `value` holds a customized layout of a shape this build reads.
    private static bool Customized(JsonObject value) =>
        Flag(value[CustomizedKey]) && (value[SchemaKey] is null || Integer(value[SchemaKey]) <= DeviceLayout.CurrentSchema);

    /// `document` as a JSON object, every member of it read, or null when it
    /// is not one: not JSON, a repeated key, or nested past the reader's depth.
    private static JsonObject? Parse(string document) {
        try {
            if (JsonNode.Parse(document) is not JsonObject value) return null;
            Materialize(value);
            return value;
        } catch (Exception error) when (error is JsonException or ArgumentException or InvalidOperationException) {
            return null;
        }
    }

    /// Reads every member of `node`, so a repeated key throws here, while the
    /// document is parsed, rather than wherever it is first read.
    private static void Materialize(JsonNode? node) {
        switch (node) {
            case JsonObject value:
                foreach (var member in value) Materialize(member.Value);
                break;
            case JsonArray array:
                foreach (var entry in array) Materialize(entry);
                break;
        }
    }

    private static bool Flag(JsonNode? node) => node is JsonValue value && value.TryGetValue(out bool on) && on;

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;

    private static long? Integer(JsonNode? node) => node is JsonValue value && value.TryGetValue(out long number) ? number : null;

    private static double? Number(JsonNode? node) => node is JsonValue value && value.TryGetValue(out double number) ? number : null;

    #endregion
}
