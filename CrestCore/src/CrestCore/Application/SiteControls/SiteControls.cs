using CrestCore.Application;

namespace CrestCore.Contracts;

/// The complete Site Controls panel for a page the asking window currently hosts.
/// Refused when the window or page went away, or its Space may not be shown.
[RefreshedBy(
    typeof(PageChanged), typeof(PageRemoved), typeof(WindowChanged), typeof(WindowClosed),
    typeof(WorkspaceChanged), typeof(SpaceSettingsChanged), typeof(SpaceLockChanged), typeof(SitePermissionsChanged),
    typeof(FilterListsChanged), typeof(SiteContentBlockingChanged), typeof(EnginesChanged))]
public sealed record SiteControls(Guid WindowId, Guid PageId, bool HasCertificate) : Query<SiteControlsContent> {
    #region Actions - Answering

    /// Prepares all rows together so saved site decisions appear on the first frame.
    internal override SiteControlsContent Answer(CrestApp app) {
        if (SiteControlTarget.VisiblePage(app, WindowId, PageId) is not { } page)
            throw new Rejected(new UnknownPage(PageId));
        var target = SiteControlTarget.Capture(page);
        var live = page.Live;
        var host = target.Origin is { } site ? SiteControlDisplayText.FromHost(site.Host) : null;
        var title = SiteControlDisplayText.From(page.SiteControlTitle);
        SettingsText heading = !string.IsNullOrEmpty(title) ? new SettingsLiteralText(Text: title)
            : host is { Length: > 0 } visibleHost ? new SettingsLiteralText(Text: visibleHost)
            : new SiteControlLabelText(Label: SiteControlLabel.Controls);
        bool showsExtensions = !page.SiteControlShowsError && page.Engine.Supports(EngineCapability.Extensions) && !app.Device.IsPrivate(page.SpaceId);
        return new(
            Target: target,
            Heading: heading,
            Host: host,
            Connection: page.SiteConnection(security: live.Security, origin: target.Origin, hasCertificate: HasCertificate),
            Blocking: Blocking(app, page, target),
            Permissions: Permissions(app, target),
            Actions: page.SiteControlShowsError ? [] : QuickActions(app.Device.Platform, page, target),
            DataActions: DataActions(target),
            Install: showsExtensions ? Listing(app, page, target) : null,
            ShowsExtensions: showsExtensions);
    }

    /// Uses the content blocking ledger to decide whether the toggle applies and its current setting.
    private static SiteBlockingReading? Blocking(CrestApp app, Page page, SiteControlTarget target) {
        if (target.Origin is not { } origin || !page.Engine.Supports(EngineCapability.ContentBlocking)
            || !app.Device.Blocks(page.SpaceId, origin: null)) return null;
        bool blocks = app.Device.Blocks(page.SpaceId, origin);
        return new(
            Title: new SiteControlLabelText(Label: SiteControlLabel.Blocking),
            AccessibilityTitle: new SiteControlNamedText(Label: blocks ? SiteControlLabel.TurnOffBlocking : SiteControlLabel.TurnOnBlocking,
                Argument: SiteControlDisplayText.FromHost(origin.Host)),
            Switch: new SettingsSwitchControl(IsOn: blocks, Toggle: new SettingsImmediateCommit(
                Intent: new SetPageBlocking(Target: target, Blocks: !blocks))));
    }

    /// Reads the current Space's choices through the same ledger the permission menu writes.
    private static IReadOnlyList<PanelPermissionReading> Permissions(CrestApp app, SiteControlTarget target) =>
        target.Origin is { } origin
            ? [.. SitePermission.All.Where(permission => permission.Platforms.Contains(app.Device.Platform))
                .Select(permission => Permission(app, target, origin, permission))]
            : [];

    /// Composes the accessible name from the localized permission and current decision.
    private static PanelPermissionReading Permission(CrestApp app, SiteControlTarget target, SiteOrigin origin, SitePermission permission) {
        var decision = app.Device.Answer(new SiteDecision(SpaceId: target.SpaceId, Origin: origin, Permission: permission, Detail: null)).Decision;
        SettingsText selected = decision.Asks ? new SiteControlPermissionAsk(Permission: permission)
            : new SiteControlDecisionTitle(Decision: decision);
        return new(
            Permission: permission,
            Selection: selected,
            AccessibilityTitle: new SiteControlPairText(Label: SiteControlLabel.PermissionSelection,
                First: new SiteControlPermissionTitle(Permission: permission), Second: selected),
            Menu: new SiteControlsPermissionMenu(Target: target, Permission: permission));
    }

    /// Supplies the window's quick actions in the order they are shown.
    private static IReadOnlyList<SiteControlButton> QuickActions(DevicePlatform platform, Page page, SiteControlTarget target) {
        var actions = new List<SiteControlButton> {
            new SiteControlCommitButton(Control: Action(SiteControlAction.CopyLink, new CopySiteControlLink(Target: target), compact: true))
        };
        if (platform.OffersShareInSiteControlQuickActions && SiteControlAction.Share.IsOffered(platform, page.Engine.Supports))
            actions.Add(new SiteControlCommitButton(Control: Action(SiteControlAction.Share,
                new PerformSiteControlAction(Action: SiteControlAction.Share, Context: target.CommandContext()), compact: true)));
        actions.Add(new SiteControlReloadButton(Control: Action(SiteControlAction.ReloadPage,
            new AcceptSiteControl(Target: target), compact: true)));
        if (page.Engine.Supports(EngineCapability.Inspector))
            actions.Add(new SiteControlInspectButton(Control: Action(SiteControlAction.InspectElement,
                new AcceptSiteControl(Target: target), compact: false)));
        return actions;
    }

    /// Settings controls and typed commits use the action's existing title and symbol.
    private static SettingsActionControl Action(SiteControlAction action, Intent intent, bool compact) =>
        new(Title: compact ? new SiteControlActionShortTitle(Action: action) : new SiteControlActionTitle(Action: action),
            Symbol: action.Symbol, IsDestructive: false, Action: new SettingsImmediateCommit(Intent: intent), StandsAtEnd: false);

    /// Site data is available only for a site, and uses the existing category offerings.
    private static IReadOnlyList<SiteControlDataAction> DataActions(SiteControlTarget target) =>
        target.Origin is null ? [] : [.. BrowsingDataCategory.All.Where(category => category.ClearsBySite).Select(category =>
            new SiteControlDataAction(Title: new SiteControlDataTitle(Category: category), Symbol: category.Symbol,
                Request: new ClearPageSiteData(Target: target, Category: category, RequestId: Guid.Empty)))];

    /// The existing extensions authority decides whether this Space may install.
    private static StoreListingInstall? Listing(CrestApp app, Page page, SiteControlTarget target) =>
        page.SiteControlListingExtensionId is { } id
            && app.Extensions.Refusal(page.SpaceId, page.Engine.Kind) is null
            ? new(Title: new SiteControlLabelText(Label: SiteControlLabel.InstallExtension), Target: target, ExtensionId: id)
            : null;

    #endregion
}
