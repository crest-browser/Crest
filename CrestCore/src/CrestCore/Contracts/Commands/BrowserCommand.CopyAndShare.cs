using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand CopyPageLink = new(Kinds.CopyPageLink, name: "copyPageLink", CommandSection.CopyAndShare,
        title: "Copy Page Link", symbol: "link", shortcuts: Everywhere(Character("c", Command | Shift)),
        searchTerms: "copy url address clipboard", whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        shortTitle: "Copy Link", summary: "Copies the page’s link, cleaned of trackers.",
        button: new(CommandButtonView.Plain, ShowsWithSite: true, GivesWayWhenNarrow: true), formerNames: ["copyLink"],
        perform: run => {
            if (run.CommandPage?.CopiedLink(run) is { } link) run.Request(new CopyLinkUrls([link]));
        });

    public static readonly BrowserCommand CopyPageLinkAsMarkdown = new(Kinds.CopyPageLinkAsMarkdown,
        name: "copyPageLinkAsMarkdown", CommandSection.CopyAndShare, title: "Copy Page Link as Markdown", symbol: "doc.on.clipboard",
        shortcuts: ElseOnWindows(Character("c", Command | Option | Shift), windows: null),
        searchTerms: "copy url address markdown clipboard", whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        formerNames: ["copyLinkAsMarkdown"],
        perform: run => {
            if (run.CommandPage?.CopiedLink(run) is { } link) run.Request(new CopyLinkMarkdown(link));
        });

    // Copies the page's title as it reads in the tab, without its address.
    public static readonly BrowserCommand CopyPageTitle = new(Kinds.CopyPageTitle, name: "copyPageTitle", CommandSection.CopyAndShare,
        title: "Copy Page Title", symbol: "textformat", searchTerms: "copy title name heading clipboard",
        availableWhen: ShowingWebPage, actsOnPage: true,
        formerNames: ["copyTitle"],
        perform: run => {
            if (run.CommandPage is { Live.Title: { Length: > 0 } title }) run.Request(new CopyPlainText(title));
        });

    // Shows the page's address as a code another device's camera reads, in
    // Site Controls.
    public static readonly BrowserCommand ShowPageQRCode = new(Kinds.ShowPageQRCode, name: "showPageQRCode", CommandSection.CopyAndShare,
        title: "Show QR Code", symbol: "qrcode", searchTerms: "qr code scan camera phone send link address",
        availableWhen: ShowingWebPage, actsOnPage: true,
        formerNames: ["showQRCode"],
        perform: run => {
            if (run.CommandPage is { } page && page.CopiedLink(run) is { } link) run.Request(new ShowPageQrCode(page.Id, link));
        });

    public static readonly BrowserCommand SharePage = new(Kinds.SharePage, name: "sharePage", CommandSection.CopyAndShare,
        title: "Share Page", symbol: "square.and.arrow.up", menuTitle: "Share…",
        actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        shortTitle: "Share", summary: "Shares the page’s link, cleaned of trackers.", formerNames: ["share"],
        perform: run => {
            if (run.CommandPage is { } page && page.CopiedLink(run) is { } link) run.Request(new ShareHostPage(page.Id, link));
        });

    // Windows captures a page on Ctrl+Shift+S, the key Windows uses for it.
    public static readonly BrowserCommand CapturePage = new(Kinds.CapturePage, name: "capturePage", CommandSection.CopyAndShare,
        title: "Capture Page", symbol: "camera", searchTerms: "screenshot snapshot region selection image clipboard",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("2", Command | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Windows, Character("s", Command | Shift), YieldsToOverrides: false)
        ],
        requiredCapability: EngineCapability.ViewportCapture,
        supportedOn: platform => platform.SupportsPageCapture,
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && (page?.CanCapture ?? true),
        whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { HasDocument: true } page && page.Supports(EngineCapability.ViewportCapture)
                && run.PageAllows(facts => facts.CanCapture)) {
                run.Request(new TogglePageCapture(page.Id));
            }
        });

    public static readonly BrowserCommand ExportPDF = new(Kinds.ExportPDF, name: "exportPDF", CommandSection.CopyAndShare,
        title: "Export as PDF", symbol: "doc.richtext", menuTitle: "Export as PDF…",
        actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CommandPage is { HasDocument: true } page && page.Supports(EngineCapability.Pdf))
                run.Request(new ExportPageAsPdf(page.Id));
        });

    public static readonly BrowserCommand SaveWebArchive = new(Kinds.SaveWebArchive, name: "saveWebArchive",
        CommandSection.CopyAndShare, title: "Save Web Archive", symbol: "square.and.arrow.down", menuTitle: "Save Web Archive…",
        actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CommandPage is { HasDocument: true } page && page.Supports(EngineCapability.WebArchive))
                run.Request(new SavePageAsWebArchive(page.Id));
        });

    #endregion
}
