using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// A page keeps the matches of the search while the person changes their keys.
public sealed record ShortcutSettingsList(ShortcutMatches Matches, IReadOnlyList<ShortcutSettingsGroup> Groups,
    IReadOnlyList<KeyCap>? SearchedCaps, SettingsConfirmedCommit? ResetAll);

/// One card of commands, or the keys the system keeps.
public sealed record ShortcutSettingsGroup(string Id, SettingsText Title, IReadOnlyList<ShortcutSettingsRow> Rows);

#endregion

/// Searches by words or keys. While the search stays the same, pass back
/// its matches so a change of keys does not move the row being edited.
[RefreshedBy(typeof(ShortcutsChanged))]
public sealed record ReadShortcutSettings(string Text, ShortcutFilter Filter, KeyCombination? Keys, ShortcutMatches? Keeping)
    : Query<ShortcutSettingsList> {
    #region Actions - Answering

    internal override ShortcutSettingsList Answer(CrestApp app) {
        var offered = Engines.OfferedCommands(app.RegisteredEngines(), app.Device);
        lock (app.Device.Gate) {
            var shown = app.Device.Shortcuts(offered);
            var matches = Keeping ?? Find(app.Device, offered);
            var caps = Keys is null ? null : KeyCap.Of(Keys, app.Device.Platform);
            return new(matches, Groups(shown, matches), caps, ResetAll(shown.IsCustomized));
        }
    }

    internal static SettingsConfirmedCommit? ResetAll(bool isCustomized) => isCustomized ? new SettingsConfirmedCommit(
        new SettingsLabelText(SettingsLabel.ResetAllShortcutsQuestion), new SettingsLabelText(SettingsLabel.ResetAllShortcutsMessage),
        new SettingsLabelText(SettingsLabel.ResetCrestShortcuts), IsDestructive: true, new ResetShortcuts()) : null;

    private ShortcutMatches Find(Device device, IReadOnlyList<BrowserCommand> offered) {
        if (Keys is null) return device.FindShortcuts(Text, Filter, offered);
        var holders = device.ShortcutHolders(Keys, offered);
        return new([.. holders.Commands.Select(command => new CommandMatch(command, null))], holders.Fixed is { } kept ? [kept] : []);
    }

    /// Section order is the catalog's. The first hit for a number stands
    /// for the entire row, with its symbol and the word that found it.
    private static List<ShortcutSettingsGroup> Groups(ShortcutsChanged shown, ShortcutMatches matches) {
        var bindings = shown.Bindings.ToDictionary(binding => binding.Command);
        var numbered = shown.Numbered.ToDictionary(row => row.Target);
        var listed = new HashSet<NumberedSelectionTarget>();
        var cards = new List<ShortcutSettingsGroup>();
        var bySection = matches.Matches.ToLookup(match => match.Command.Section);
        foreach (var section in CommandSection.All) {
            var rows = new List<ShortcutSettingsRow>();
            foreach (var match in bySection[section]) {
                if (!bindings.TryGetValue(match.Command, out var binding)) continue;
                if (match.Command.Selects is { } target && numbered.TryGetValue(target, out var numbers)) {
                    if (listed.Add(target)) rows.Add(ShortcutSettingsRow.For(match, numbers));
                } else rows.Add(ShortcutSettingsRow.For(match, binding));
            }
            if (rows.Count > 0) cards.Add(new(section.Name, new SettingsCommandSectionText(section), rows));
        }
        var kept = shown.Fixed.Where(binding => matches.Fixed.Contains(binding.Shortcut)).Select(ShortcutSettingsRow.For).ToArray();
        var system = ShortcutFilter.SetBySystem;
        if (kept.Length > 0) cards.Add(new(system.Name, new SettingsShortcutFilterText(system), kept));
        return cards;
    }

    #endregion
}
