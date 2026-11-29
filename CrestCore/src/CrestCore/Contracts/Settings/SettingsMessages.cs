namespace CrestCore.Contracts;

/// The Settings destinations and per-Space tabs this device offers now, in
/// display order: the leading sidebar list, the trailing sidebar list after
/// Spaces, every offered destination (including Space-hosted and child
/// destinations), and the per-Space tabs.
public sealed record SettingsCatalogAnswer(
    IReadOnlyList<SettingsDestination> Leading,
    IReadOnlyList<SettingsDestination> Trailing,
    IReadOnlyList<SettingsDestination> Offered,
    IReadOnlyList<SettingsSpaceTab> SpaceTabs);
