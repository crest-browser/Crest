using System.Text.Json.Serialization;

using CrestCore.Contracts;

namespace CrestCore.Application;

[JsonSourceGenerationOptions(PropertyNamingPolicy = JsonKnownNamingPolicy.CamelCase, RespectNullableAnnotations = true)]
[JsonSerializable(typeof(AddressRecord))]
internal sealed partial class AddressVaultJson : JsonSerializerContext;
