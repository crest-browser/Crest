using System.Text.Json;
using System.Text.Json.Nodes;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// This device's layout as the device store keeps it: one JSON document that
/// names every edge and piece kind by its name. An item whose kind this build
/// does not know is read as a kept item and written back as the store held it,
/// and so is an edge this build does not know. A document of a later shape is
/// read as read-only, so this build never writes over it; a document that does
/// not read at all reads as none. Writing keeps the members a later build
/// added.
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

    #endregion

    #region Actions - Reading

    /// The layout `document` holds, or null when there is none or it does not
    /// read.
    public static DeviceLayout? Read(string? document) {
        if (document is null || Parse(document) is not { } value) return null;
        var schema = Integer(value[SchemaKey]) ?? DeviceLayout.CurrentSchema;
        var revision = Integer(value[RevisionKey]) ?? 0;
        var customized = value[CustomizedKey] is JsonValue flag && flag.TryGetValue(out bool on) && on;
        List<LayoutRegion> regions = [];
        if (value[RegionsKey] is JsonArray stored)
            foreach (var node in stored)
                if (node is JsonObject region && RegionFrom(region) is { } read) regions.Add(read);
        return new((int)schema, revision, customized, IsReadOnly: schema > DeviceLayout.CurrentSchema, regions);
    }

    private static LayoutRegion? RegionFrom(JsonObject region) {
        if (LayoutEdge.Named(Text(region[EdgeKey])) is not { } edge) return null;
        var extent = Number(region[ExtentKey]) ?? 0;
        var autoHides = region[AutoHidesKey] is JsonValue flag && flag.TryGetValue(out bool on) && on;
        return new(edge, extent, autoHides, Items(region[ItemsKey]));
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
        var grows = item[GrowsKey] is JsonValue flag && flag.TryGetValue(out bool on) && on;
        return new LayoutPiece(id, kind, (int)(Integer(item[UnitsKey]) ?? 1), grows);
    }

    #endregion

    #region Actions - Writing

    /// `layout` as its one document, over `kept`, the document the store
    /// holds now: its members, items and edges this build does not know stay.
    public static string Write(DeviceLayout layout, string? kept) {
        ArgumentNullException.ThrowIfNull(layout);
        var document = kept is null ? [] : Parse(kept) ?? [];
        Dictionary<Guid, JsonObject> keptItems = [];
        List<JsonObject> keptRegions = [];
        if (document[RegionsKey] is JsonArray stored)
            foreach (var node in stored) {
                if (node is not JsonObject region) continue;
                if (LayoutEdge.Named(Text(region[EdgeKey])) is null) keptRegions.Add((JsonObject)region.DeepClone());
                else Collect(region[ItemsKey], keptItems);
            }
        document[SchemaKey] = layout.Schema;
        document[RevisionKey] = layout.Revision;
        document[CustomizedKey] = layout.IsCustomized;
        JsonArray regions = [];
        foreach (var region in layout.Regions)
            regions.Add((JsonNode)new JsonObject {
                [EdgeKey] = region.Edge.Name,
                [ExtentKey] = region.Extent,
                [AutoHidesKey] = region.AutoHides,
                [ItemsKey] = ItemNodes(region.Items, keptItems)
            });
        foreach (var region in keptRegions) regions.Add((JsonNode)region);
        document[RegionsKey] = regions;
        return document.ToJsonString();
    }

    private static JsonArray ItemNodes(IReadOnlyList<LayoutItem> items, Dictionary<Guid, JsonObject> keptItems) {
        JsonArray nodes = [];
        foreach (var item in items) {
            var node = ItemNode(item, keptItems);
            if (node is not null) nodes.Add((JsonNode)node);
        }
        return nodes;
    }

    /// One item's node: a piece or a row as this build writes it, or a kept
    /// item as the store held it, which is lost only if the store no longer
    /// holds it.
    private static JsonObject? ItemNode(LayoutItem item, Dictionary<Guid, JsonObject> keptItems) => item switch {
        LayoutPiece piece => new JsonObject {
            [IdKey] = piece.Id.ToString(),
            [KindKey] = piece.Kind.Name,
            [UnitsKey] = piece.Units,
            [GrowsKey] = piece.Grows
        },
        LayoutRow row => new JsonObject { [IdKey] = row.Id.ToString(), [RowKey] = ItemNodes(row.Items, keptItems) },
        _ => keptItems.TryGetValue(item.Id, out var stored) ? (JsonObject)stored.DeepClone() : null
    };

    /// Every item `node` holds, rows' items too, by identity.
    private static void Collect(JsonNode? node, Dictionary<Guid, JsonObject> into) {
        if (node is not JsonArray array) return;
        foreach (var entry in array) {
            if (entry is not JsonObject item || !Guid.TryParse(Text(item[IdKey]), out var id)) continue;
            into[id] = item;
            Collect(item[RowKey], into);
        }
    }

    #endregion

    #region Actions - Support

    private static JsonObject? Parse(string document) {
        try {
            return JsonNode.Parse(document) as JsonObject;
        } catch (JsonException) {
            return null;
        }
    }

    private static string? Text(JsonNode? node) => node is JsonValue value && value.TryGetValue(out string? text) ? text : null;

    private static long? Integer(JsonNode? node) => node is JsonValue value && value.TryGetValue(out long number) ? number : null;

    private static double? Number(JsonNode? node) => node is JsonValue value && value.TryGetValue(out double number) ? number : null;

    #endregion
}
