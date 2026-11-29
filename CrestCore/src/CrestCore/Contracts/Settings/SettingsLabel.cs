namespace CrestCore.Contracts;

/// The words a Settings page shows beside what its own fixed sets name, such
/// as a slider's readout. Each member's `Text` is the Mac's String Catalog key
/// for the same words, `%lld` standing for a count, so both platforms read one
/// translation. A label travels as its index in `All`, so `All` is
/// append-only.
public sealed class SettingsLabel {
    #region Static Variables

    /// A length of time that is none at all, as `CrestSettingSliderReadout.milliseconds(zero:)` names it.
    public static readonly SettingsLabel Instant = new(name: "instant", text: "Instant");

    /// A length of time in milliseconds, as `CrestSettingSliderReadout.milliseconds(zero:)` writes it.
    public static readonly SettingsLabel Milliseconds = new(name: "milliseconds", text: "%lld ms");

    /// The question asked before the palette forgets what it learned, as `BrowserPaletteTypingSettingsSection` asks it.
    public static readonly SettingsLabel ClearLearnedChoicesQuestion = new(name: "clearLearnedChoicesQuestion",
        text: "Clear what the palette learned?");

    /// What forgetting the palette's learned choices does, under that question.
    public static readonly SettingsLabel ClearLearnedChoicesMessage = new(name: "clearLearnedChoicesMessage",
        text: "The palette forgets which results you chose for what you typed.");

    /// The button that confirms forgetting them.
    public static readonly SettingsLabel ClearLearnedChoices = new(name: "clearLearnedChoices", text: "Clear Learned Choices");

    // Ad Blocking

    /// Shown beside Blocking when a filter list was turned against the chosen level.
    public static readonly SettingsLabel Customized = new(name: "customized", text: "Customized");

    /// Shown under a filter list whose last update attempt failed.
    public static readonly SettingsLabel FilterListUpdateFailed = new(name: "filterListUpdateFailed", text: "Couldn’t update");

    /// Shown beside Updated while filter list updates are running.
    public static readonly SettingsLabel FilterListUpdating = new(name: "filterListUpdating", text: "Updating…");

    /// Shown beside Updated before any active filter list has downloaded.
    public static readonly SettingsLabel FilterListNotYetUpdated = new(name: "filterListNotYetUpdated", text: "Not yet");

    /// Button that checks filter list updates immediately.
    public static readonly SettingsLabel FilterListUpdateNow = new(name: "filterListUpdateNow", text: "Update Now");

    /// Accessibility label for the custom filter list address input.
    public static readonly SettingsLabel FilterListAddress = new(name: "filterListAddress", text: "Filter list address");

    /// Button that subscribes to the entered custom filter list address.
    public static readonly SettingsLabel AddFilterList = new(name: "addFilterList", text: "Add List");

    /// Shown under a custom filter list that exceeded the core's size or rule limit.
    public static readonly SettingsLabel FilterListTooLarge = new(name: "filterListTooLarge", text: "Too large to use");

    /// Accessibility label and tooltip for removing a custom filter list.
    public static readonly SettingsLabel RemoveFilterList = new(name: "removeFilterList", text: "Remove %@");

    /// Shown when the person tries to add more custom filter lists than the core keeps.
    public static readonly SettingsLabel CustomFilterListLimitReached = new(name: "customFilterListLimitReached",
        text: "You can add up to %lld lists.");

    /// Shown when the entered custom filter list address is not a valid https URL.
    public static readonly SettingsLabel EnterHttpsAddress = new(name: "enterHttpsAddress", text: "Enter an https address.");

    /// Button that discards unsaved edits in My Filters.
    public static readonly SettingsLabel Revert = new(name: "revert", text: "Revert");

    /// Button that saves edits in My Filters.
    public static readonly SettingsLabel Save = new(name: "save", text: "Save");

    /// Shown when My Filters exceeds the core's maximum size.
    public static readonly SettingsLabel CustomFiltersTooLarge = new(name: "customFiltersTooLarge",
        text: "These filters are too long to keep.");

    /// Search field placeholder and label for long blocking-off site lists.
    public static readonly SettingsLabel SearchSites = new(name: "searchSites", text: "Search Sites");

    /// Shown when no sites have blocking turned off.
    public static readonly SettingsLabel NoBlockingSites = new(name: "noBlockingSites", text: "None");

    /// Shown when a site search matches none of the sites with blocking off.
    public static readonly SettingsLabel NoSitesFound = new(name: "noSitesFound", text: "No Sites Found");

    /// Accessibility label and tooltip for turning blocking back on for a site.
    public static readonly SettingsLabel TurnOnBlockingForSite = new(name: "turnOnBlockingForSite",
        text: "Turn on blocking for %@");

    // Shortcuts

    /// Placeholder and accessibility label for the shortcut search field.
    public static readonly SettingsLabel SearchShortcuts = new(name: "searchShortcuts", text: "Search shortcuts");

    /// Button that asks to restore every Crest shortcut to its default.
    public static readonly SettingsLabel ResetAllEllipsis = new(name: "resetAllEllipsis", text: "Reset All…");

    /// Badge shown beside a customized shortcut recorder.
    public static readonly SettingsLabel CustomShortcut = new(name: "customShortcut", text: "Custom");

    /// Tooltip for a shortcut row's actions menu button.
    public static readonly SettingsLabel ShortcutActions = new(name: "shortcutActions", text: "Shortcut Actions");

    /// Accessibility label for a shortcut row's actions menu button.
    public static readonly SettingsLabel ShortcutActionsForCommand = new(name: "shortcutActionsForCommand",
        text: "Actions for %@");

    /// Confirmation title when recorded keys already belong to another command.
    public static readonly SettingsLabel ShortcutAlreadyInUse = new(name: "shortcutAlreadyInUse",
        text: "Shortcut Already in Use");

    /// Confirmation button when replacing another command's shortcut.
    public static readonly SettingsLabel ReplaceExistingShortcut = new(name: "replaceExistingShortcut",
        text: "Replace Existing Shortcut");

    /// Confirmation title when resetting all Crest shortcuts.
    public static readonly SettingsLabel ResetAllShortcutsQuestion = new(name: "resetAllShortcutsQuestion",
        text: "Reset all Crest shortcuts?");

    /// Confirmation message when resetting all Crest shortcuts.
    public static readonly SettingsLabel ResetAllShortcutsMessage = new(name: "resetAllShortcutsMessage",
        text: "Every Crest command will return to its default shortcut.");

    /// Destructive confirmation button for resetting all Crest shortcuts.
    public static readonly SettingsLabel ResetCrestShortcuts = new(name: "resetCrestShortcuts",
        text: "Reset Crest Shortcuts");

    /// Footnote under the shortcut groups.
    public static readonly SettingsLabel ShortcutGuidance = new(name: "shortcutGuidance",
        text: "Click a shortcut, then press the new keys.");

    /// Validation message for an unusable shortcut on keyboards with Command and Option.
    public static readonly SettingsLabel InvalidShortcutWithCommand = new(name: "invalidShortcutWithCommand",
        text: "Use a function key, or a key with Command, Option, Control, or Shift.");

    /// Validation message for an unusable shortcut on keyboards with Ctrl and Alt.
    public static readonly SettingsLabel InvalidShortcutWithCtrl = new(name: "invalidShortcutWithCtrl",
        text: "Use a function key, or a key with Ctrl, Alt, or Shift.");

    /// Prompt shown inside a shortcut recorder while armed.
    public static readonly SettingsLabel TypeShortcut = new(name: "typeShortcut", text: "Type Shortcut");

    /// Tooltip on a shortcut recorder button.
    public static readonly SettingsLabel ShortcutRecorderHelp = new(name: "shortcutRecorderHelp",
        text: "Click, then press the new shortcut");

    /// Accessibility label on a shortcut recorder button.
    public static readonly SettingsLabel ShortcutForCommand = new(name: "shortcutForCommand", text: "Shortcut for %@");

    /// Empty search state for Shortcuts on Windows (Apple uses SwiftUI's ContentUnavailableView.search).
    public static readonly SettingsLabel NoResultsForQuery = new(name: "noResultsForQuery", text: "No Results for “%@”");

    /// Conflict message when one command holds the recorded shortcut.
    public static readonly SettingsLabel ShortcutAssignedSingle = new(name: "shortcutAssignedSingle",
        text: "%@ is assigned to %@. Replacing it will clear the shortcut from that command.");

    /// Conflict message when several commands hold the recorded shortcut.
    public static readonly SettingsLabel ShortcutAssignedMultiple = new(name: "shortcutAssignedMultiple",
        text: "%@ is assigned to %@. Replacing it will clear the shortcut from those commands.");

    // Feature Flags

    /// Shown when the engine's feature flags page cannot be displayed.
    public static readonly SettingsLabel FeatureFlagsUnavailable = new(name: "featureFlagsUnavailable",
        text: "Feature Flags Unavailable");

    /// Accessibility title for the embedded Chromium feature flags surface on Windows.
    public static readonly SettingsLabel ChromiumFeatureFlags = new(name: "chromiumFeatureFlags",
        text: "Chromium Feature Flags");

    // Resets

    /// The accessibility name and help of a row's reset, naming the row, as `CrestSettingRow` says it.
    public static readonly SettingsLabel ResetSettingToDefault = new(name: "resetSettingToDefault", text: "Reset %@ to default");

    /// The item of a row's menu that puts the row back, as `CrestSettingRow`'s context menu offers it.
    public static readonly SettingsLabel ResetToDefault = new(name: "resetToDefault", text: "Reset to Default");

    /// A group's one Reset on its header, as `CrestSettingsGroup` shows it.
    public static readonly SettingsLabel Reset = new(name: "reset", text: "Reset");

    /// The accessibility name of a group's Reset, naming the group, as `CrestSettingsGroup` says it.
    public static readonly SettingsLabel ResetGroupToDefaults = new(name: "resetGroupToDefaults", text: "Reset %@ to defaults");

    public static IReadOnlyList<SettingsLabel> All { get; } = [
        Instant, Milliseconds, ClearLearnedChoicesQuestion, ClearLearnedChoicesMessage, ClearLearnedChoices,
        Customized, FilterListUpdateFailed, FilterListUpdating, FilterListNotYetUpdated, FilterListUpdateNow,
        FilterListAddress, AddFilterList, FilterListTooLarge, RemoveFilterList, CustomFilterListLimitReached,
        EnterHttpsAddress, Revert, Save, CustomFiltersTooLarge, SearchSites, NoBlockingSites, NoSitesFound,
        TurnOnBlockingForSite, SearchShortcuts, ResetAllEllipsis, CustomShortcut, ShortcutActions,
        ShortcutActionsForCommand, ShortcutAlreadyInUse, ReplaceExistingShortcut, ResetAllShortcutsQuestion,
        ResetAllShortcutsMessage, ResetCrestShortcuts, ShortcutGuidance, InvalidShortcutWithCommand,
        InvalidShortcutWithCtrl, TypeShortcut, ShortcutRecorderHelp, ShortcutForCommand, NoResultsForQuery,
        ShortcutAssignedSingle, ShortcutAssignedMultiple, FeatureFlagsUnavailable, ChromiumFeatureFlags,
        ResetSettingToDefault, ResetToDefault, Reset, ResetGroupToDefaults
    ];

    #endregion

    #region Variables

    public string Name { get; }

    /// The English words, which are also their catalog key.
    [Localized(AllowsFormat = true)]
    public string Text { get; }

    #endregion

    #region Constructors

    private SettingsLabel(string name, string text) {
        Name = name;
        Text = text;
    }

    #endregion

    #region Actions - Lookup

    public static SettingsLabel? Named(string? name) => All.FirstOrDefault(label => label.Name == name);

    #endregion
}
