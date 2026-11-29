/**
 * A named WebUI operation handled by `DesktopBridge::OnCall` in Crest's
 * Chromium shell (`crest_desktop_ui.cc`). Each member owns its wire spelling.
 */
export class ShellRequest {
    // #region Static Variables

    public static readonly hello = new ShellRequest("hello");
    public static readonly shortcuts = new ShellRequest("shortcuts");
    public static readonly create = new ShellRequest("create");
    public static readonly dispatch = new ShellRequest("dispatch");
    public static readonly query = new ShellRequest("query");
    public static readonly registerEngine = new ShellRequest("registerEngine");
    public static readonly request = new ShellRequest("request");
    public static readonly embed = new ShellRequest("embed");
    public static readonly window = new ShellRequest("window");
    public static readonly downloadDestination = new ShellRequest("downloadDestination");
    public static readonly fetchText = new ShellRequest("fetchText");
    public static readonly runExtension = new ShellRequest("runExtension");
    public static readonly verifyOwner = new ShellRequest("verifyOwner");
    public static readonly copy = new ShellRequest("copy");
    public static readonly certificate = new ShellRequest("certificate");
    public static readonly openDownload = new ShellRequest("openDownload");
    public static readonly showDownload = new ShellRequest("showDownload");
    public static readonly launchOpens = new ShellRequest("launchOpens");
    public static readonly defaultBrowser = new ShellRequest("defaultBrowser");
    public static readonly openDefaultApps = new ShellRequest("openDefaultApps");
    public static readonly updateSettings = new ShellRequest("updateSettings");
    public static readonly updateFeed = new ShellRequest("updateFeed");
    public static readonly installUpdate = new ShellRequest("installUpdate");

    /** Every operation the interface can send to Crest's Chromium shell. */
    public static readonly all: readonly ShellRequest[] = [
        ShellRequest.hello,
        ShellRequest.shortcuts,
        ShellRequest.create,
        ShellRequest.dispatch,
        ShellRequest.query,
        ShellRequest.registerEngine,
        ShellRequest.request,
        ShellRequest.embed,
        ShellRequest.window,
        ShellRequest.downloadDestination,
        ShellRequest.fetchText,
        ShellRequest.runExtension,
        ShellRequest.verifyOwner,
        ShellRequest.copy,
        ShellRequest.certificate,
        ShellRequest.openDownload,
        ShellRequest.showDownload,
        ShellRequest.launchOpens,
        ShellRequest.defaultBrowser,
        ShellRequest.openDefaultApps,
        ShellRequest.updateSettings,
        ShellRequest.updateFeed,
        ShellRequest.installUpdate,
    ];

    // #endregion

    // #region Variables

    /** The operation name passed as the second element of the `crestCore` WebUI message. */
    public readonly name: string;

    // #endregion

    // #region Constructors

    private constructor(name: string) {
        this.name = name;
    }

    // #endregion
}
