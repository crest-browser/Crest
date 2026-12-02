using System.Text.Json.Serialization;

using CrestCore.Contracts;

namespace CrestCore.Application;

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase, RespectNullableAnnotations = true)]
[JsonSerializable(typeof(CardRecord))]
internal sealed partial class CardVaultJson : JsonSerializerContext;
