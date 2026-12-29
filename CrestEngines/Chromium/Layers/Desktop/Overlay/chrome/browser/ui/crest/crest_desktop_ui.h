#ifndef CHROME_BROWSER_UI_CREST_CREST_DESKTOP_UI_H_
#define CHROME_BROWSER_UI_CREST_CREST_DESKTOP_UI_H_

#include <cstdint>
#include <map>
#include <memory>
#include <optional>
#include <string>
#include <string_view>
#include <vector>

#include "base/files/file_path.h"
#include "base/functional/callback_helpers.h"
#include "base/memory/raw_ptr.h"
#include "base/memory/weak_ptr.h"
#include "base/task/cancelable_task_tracker.h"
#include "base/values.h"
#include "chrome/browser/ui/crest/crest_core_library.h"
#include "chrome/browser/ui/crest/crest_desktop_host.h"
#include "content/public/browser/render_widget_host.h"
#include "content/public/browser/render_widget_host_observer.h"
#include "content/public/browser/web_contents_observer.h"
#include "content/public/browser/web_ui_controller.h"
#include "content/public/browser/web_ui_message_handler.h"
#include "content/public/browser/webui_config.h"
#include "content/public/common/url_constants.h"
#include "ui/gfx/geometry/rect.h"
#include "ui/gfx/geometry/rect_f.h"
#include "ui/views/view_tracker.h"

class SkBitmap;

namespace gfx {
class Vector2dF;
}

namespace net {
struct RedirectInfo;
}

namespace network {
class SimpleURLLoader;
namespace mojom {
class URLResponseHead;
}
}  // namespace network

class Browser;
class GURL;

namespace extensions {
class Extension;
}

namespace url {
class Origin;
}

namespace crest {

// Where Crest's desktop interface runs.
inline constexpr char kCrestDesktopHost[] = "crest-desktop";
inline constexpr char kCrestDesktopURL[] = "chrome://crest-desktop/";

class CrestDesktopUI;
class InterfaceMenu;

class CrestDesktopUIConfig : public content::DefaultWebUIConfig<CrestDesktopUI> {
 public:
  CrestDesktopUIConfig() : DefaultWebUIConfig(content::kChromeUIScheme, kCrestDesktopHost) {}
};

// Crest's interface: the files of its bundle, read from beside the engine so
// a change to the interface needs no new engine, and its bridge to the core.
// The interface embeds the window's pages itself, with surface embeds.
class CrestDesktopUI : public content::WebUIController {
 public:
  explicit CrestDesktopUI(content::WebUI* web_ui);
  CrestDesktopUI(const CrestDesktopUI&) = delete;
  CrestDesktopUI& operator=(const CrestDesktopUI&) = delete;
  ~CrestDesktopUI() override;

 private:
  WEB_UI_CONTROLLER_TYPE_DECL();
};

// The interface's bridge to the core and the engine. A call is
// chrome.send("crestCore", [id, op, ...arguments]); its answer arrives as
// crestCoreReply(id, status, bytes). What the core changes on its own, and
// what another window's intent changed, arrives as crestCoreChanges(status,
// bytes), and what the engine presents as crestEnginePresentation(bytes).
// Bytes are the contract wire format, base64 encoded; this side never reads
// them. The window's own state arrives as crestWindowState(state), a key
// bound to one of the interface's commands as crestShortcut(command), a page
// keeping the keys of a command that runs on a second press as
// crestPageKept(command) (empty once that is over), a request to close its
// window as crestCloseRequested(last, stack, pages, reason), and the engine's notices
// as crestEngineNotice(message, kind) and crestUnavailable(feature). The
// interface's context menus run as Windows' own (the op "menu"), a page's
// certificate shows in the system's certificate dialog (the op "certificate"),
// and the search engine's suggestions download as on the Mac ("fetchText").
// Filter list checks ("checkFilterLists") carry no addresses or bodies. A
// precision touchpad's scroll over the interface arrives with the phases the
// system gave it, which the page's wheel events leave out, as
// crestWheel(phase, momentumPhase, deltaX, deltaY, x, y, seconds): the
// phases are blink::WebMouseWheelEvent's flags, the deltas follow the DOM's
// wheel event, and the place and deltas are in CSS pixels. An extension's
// button runs its action for a page, opening the extension's popup beside the
// button as Chromium opens it from its toolbar (the op "runExtension"). A
// locked Space asks Windows Hello whether the device's owner is there, over
// the window that asks (the op "verifyOwner"), as the Mac asks
// LocalAuthentication.
//
// A page's context menu is the interface's to draw, as the Mac puts Crest's
// rows around Chromium's: it arrives as crestPageMenu(token, page, params,
// items), with params.isMainFrame identifying a main-frame menu and
// Chromium's rows each with a token of their own. The interface
// answers with the op "pageMenu" (token, and the chosen row's token or empty
// for none), which runs the row in Chromium. Alt pressed and let go on its own
// arrives as crestShortcut("showAppMenu"). The op "editPage" runs an edit
// command (undo, redo, cut, copy, paste, pasteAsPlainText, delete, selectAll)
// in a page the window shows, the one named or else the one with the
// keyboard. The window op "fullscreen" toggles the window's full screen,
// answering {"fullscreen"}, and "bringAllToFront" brings every Crest window
// forward, this one on top.
// The op "pageZoom" reads the page's zoom factor and subsequent changes are
// heard as crestPageZoomChanged(page, factor).
//
// Links and documents other apps hand Crest arrive at the browser window in
// use as crestOpenExternal(urls, stack) once its interface has taken the ones
// a launch brought (the op "launchOpens").
//
// A window is of a kind, which `hello` answers as "kind": "browser",
// "private", "quick" or "blank" (with "privateNumber" for a private window).
// Each private window opens addresses in new tabs. Once its session starts,
// "windowOpens" takes the addresses the window queued, and later ones arrive
// as crestOpenAddresses(urls). A Quick Window shows its opener's request in
// "quick", and a blank window names the Space it borrows in "blank":
// {spaceId, profileId}. The op "window" opens them: "private" opens a new
// private window, or with an address, brings the last-used private window
// forward (or opens one) to open it in a new tab; "privateNumber" updates a
// private window's title number to match the core; "quick" opens a Quick Window
// with the request, and "app" for a link another app handed Crest, answering
// {"window"}. The action "blank" takes the borrowed Space ID and profile ID. A
// browser window's interface, and each private window's, keep the shell told
// which of their Spaces holds each profile (the op "placements", {profile: space}),
// which places the windows the engine opens for itself, such as a page's
// popup, as the core's EngineWindowPlacement places them on the Mac. Whether Crest is the default browser
// is Windows' to say (the op "defaultBrowser") and the person's to choose in
// Windows' Settings, which the op "openDefaultApps" opens on Crest's page. An
// installed Crest reads its update settings ("updateSettings") and feeds
// ("updateFeed"), and installs an update ("installUpdate"), whose download is
// heard as crestUpdateProgress(received, total), and the launch after it
// reports how it went ("updateReport").
//
// Quitting is the core's to approve, as on the Mac: the interface asks the
// core (PrepareToQuit) and then the op "quit" closes every window, each
// hearing crestCloseRequested with the reason "quit". A window the person
// closes hears the reason "window", and one closing for an update "update".
//
// The system's file dialogs run over the window: Open for documents
// ("openFiles" for several or "openFile" for one, with the same title and
// filters), Save As for bytes the interface made ("saveFile") and a
// folder ("chooseFolder"). A page prints through Chromium's print preview
// ("printPage", the page named or else the one with the keyboard), and the
// clipboard's text is read for Paste and Go ("readClipboardText"). A launch
// whose core could not open its session reads its recovery checkpoint
// ("sessionRecovery"), restores it ("restoreSession", with the fingerprint
// and the encoded AppConfiguration, as crest_app_restore takes them) and
// shows the session's folder ("showSavedFiles"). A finished download's row
// or tile pictures its file as the system draws it ("downloadPicture"), and
// a drag carries the file itself out of the window, copied wherever it is
// put down ("dragDownloadFile"). The Library button piles up only files still
// where they finished ("downloadFilesPresent"). Each names downloads by
// identity, which the shell resolves to their files through the core.
class DesktopBridge : public content::WebUIMessageHandler,
                      public content::RenderWidgetHost::InputEventObserver,
                      public content::RenderWidgetHostObserver,
                      public content::WebContentsObserver {
 public:
  DesktopBridge();
  DesktopBridge(const DesktopBridge&) = delete;
  DesktopBridge& operator=(const DesktopBridge&) = delete;
  ~DesktopBridge() override;

  // The window this interface shows: its frame's, or before the frame is
  // known, the one its address names.
  std::string Window();
  // The keys this window's interface binds to its commands now.
  const std::vector<Shortcut>& shortcuts() const { return shortcuts_; }
  bool OwnsExtensionPopup(const content::WebContents* contents) const { return popup_contents_.get() == contents; }
  bool receives_addresses() const { return receives_addresses_; }
  bool receives_taskbar_commands() const { return receives_taskbar_commands_; }
  // The Space of this window that holds the profile `profile`, as its
  // interface last said, or nothing.
  std::optional<std::string> SpaceFor(const std::string& profile) const;

  void Changes(const CoreReply& batch);
  void Presentation(const std::vector<uint8_t>& presentation,
                    std::optional<gfx::RectF> link_bounds = std::nullopt);
  void PageZoomChanged(const std::string& page, double factor);
  void SidePanelsChanged();
  void LinkPull(base::DictValue report);
  void LoginOffer(const std::string& page,
                  double zoom,
                  const std::string& redacted_json);
  void LoginKey(const std::string& action);
  void Unavailable(int feature);
  void Notice(const std::string& message, const std::string& kind);
  void WindowState(const base::DictValue& state);
  void RunCommand(const std::string& command);
  void RunPageZoomStep(const std::string& page, bool zoom_in);
  void ReplaceEngineAutofillPage(const std::string& page, bool empty);
  void HistorySwipe(const std::string& page, float progress, bool complete);
  void PageKept(const std::string& command);
  // The window was asked to close, for `reason` (CloseReasonName); `stack`
  // is the windows' identities, front first, and `pages` the pages it shows.
  // The interface answers with the window op "close", or holds the close
  // while it asks the person ("holdClose") and then closes or keeps the
  // window ("cancelClose").
  void CloseRequested(bool last, base::ListValue stack, base::ListValue pages, std::string_view reason);
  // Links and documents another app handed Crest, which this window opens
  // where the core places them; `stack` is the windows' identities, front
  // first.
  void OpenExternal(base::ListValue urls, base::ListValue stack);
  void OfferExternalApplication(const std::string& request, const std::string& page,
                                const GURL& url, const url::Origin& origin);
  // Addresses this window opens in new tabs, as the private window opens
  // Open Page in Private Window's.
  void OpenAddresses(base::ListValue urls);
  // Chromium's context menu for `page`, which this window embeds, for the
  // interface to draw with Crest's rows; the interface answers with the op
  // "pageMenu" (see crest_page_menu.h).
  void PageMenu(int token, const std::string& page, base::DictValue params, base::ListValue items);

  // content::WebUIMessageHandler:
  using content::WebUIMessageHandler::IsJavascriptAllowed;
  void RegisterMessages() override;
  void OnJavascriptAllowed() override;
  void OnJavascriptDisallowed() override;
  void PrimaryPageWillBeDeactivated(content::Page&) override;

  // content::RenderWidgetHost::InputEventObserver:
  void OnInputEvent(const content::RenderWidgetHost& host,
                    const blink::WebInputEvent& event,
                    InputEventSource source) override;

  // content::RenderWidgetHostObserver:
  void RenderWidgetHostDestroyed(content::RenderWidgetHost* host) override;

 private:
  void OnCall(const base::ListValue& arguments);
  CoreReply Answer(const std::string& op, const base::ListValue& arguments);
  void Reply(const base::Value& id, const CoreReply& reply);
  // Where the file of the download the core asks about goes, answered later
  // as {"path": …} (null when the person cancels or no folder takes it), or
  // {"taken": true} when another window already answers it. It goes into
  // `directory`, the Space's own folder, when that is an absolute path, and
  // otherwise into the device's Downloads folder.
  void ResolveDownloadDestination(base::Value id, const std::string& prompt, const std::string& suggested,
                                  bool asks, const std::string& directory);
  void AnswerDownloadDestination(base::Value id, base::FilePath path);
  // Asks for documents to open in the system's Open dialog over this window,
  // titled `title`, offering the files `filters` describes as JSON,
  // [{"description", "extensions": ["html", …]}]. Answered later as
  // {"urls"}, their file addresses, empty when the person cancels.
  void OpenFiles(base::Value id, const std::string& title, const std::string& filters, bool multiple);
  // Asks where to save `bytes` in the system's Save As dialog, suggesting
  // `suggested` in the Downloads folder as a file of `extension`, which
  // `description` names, then writes them there whole. Answered later as
  // {"saved", "path"}: the path written, or with nothing saved, null when the
  // person cancelled and the chosen path when the write failed.
  void BeginPasswordFile(base::Value id, const std::string& space, std::string selection, bool importing);
  CoreLibrary* CurrentPasswordFile(const engine::Guid& space,
                                   const engine::Guid& profile,
                                   bool importing,
                                   uint64_t* session);
  void ChoosePasswordFile(const engine::Guid& space, const engine::Guid& profile,
                          std::string name, std::string selection, bool importing);
  void CommitPasswordImport(base::Value id, const std::string& review, std::string rows);
  void ComparePasswordImport(base::Value id, const std::string& review, const std::string& account);
  void CancelPasswordFile(bool document_closing = false);
  void EndPasswordFile(const CoreReply& reply);
  void SaveFile(base::Value id,
                const std::string& suggested,
                const std::string& description,
                const std::string& extension,
                std::vector<uint8_t> bytes);
  // Asks for a folder in the system's dialog, titled `title`, starting in
  // `start` or the Downloads folder. Answered later as {"path"}, null when
  // the person cancels.
  void ChooseFolder(base::Value id, const std::string& title, const std::string& start);
  // Answers {"text"}: the clipboard's text, empty when it holds none.
  void ReadClipboardText(base::Value id);
  // Answers {"png", "showsContents"}: a picture of the file the download
  // `download` finished in, fitting `width` by `height` points at `scale`
  // pixels to the point, base64 PNG, and whether it shows the file's
  // contents or only its icon (see DrawFilePicture). Answers CREST_EMPTY
  // when there is no picture: the core holds no finished, saved download of
  // that identity, its file is gone, or the system draws none.
  void DrawDownloadPicture(base::Value id,
                           const std::string& download,
                           const std::string& width,
                           const std::string& height,
                           const std::string& scale);
  // Carries the file the download named in `arguments` finished in out with
  // the pointer (CarryFile), copied wherever it is put down. Its picture is
  // the file's as DrawFilePicture draws it, at the size of its place in the
  // interface, under the pointer where the press caught it: `arguments` are
  // [id, op, download, x, y, width, height, pointerX, pointerY], the place
  // and the press in the interface's CSS pixels. Answers {"handedOn", "x",
  // "y"} once the file is put down: whether a drop target took it, and where
  // the pointer let it go, in the interface's CSS pixels. Answers CREST_EMPTY
  // when it carries nothing: the core holds no finished, saved download of
  // that identity, its file is gone, the system draws no picture of it, as
  // on Linux, the press that lifted it is over, or a file is already on its
  // way.
  void DragDownloadFile(base::Value id, const base::ListValue& arguments);
  // Begins the drag DragDownloadFile asked for once `picture` is drawn, at
  // `scale` pixels to the point, held `grip` DIPs from its top left.
  void CarryDownloadFile(base::Value id,
                         base::FilePath file,
                         gfx::Vector2dF grip,
                         float scale,
                         SkBitmap picture);
  // Answers {"present"}: those of the downloads `arguments` names after the
  // op whose files are still where the core recorded they finished, as the
  // Mac's DownloadState.finishedFileURL looks, so the Library button piles up
  // only files still there.
  void DownloadFilesPresent(base::Value id, const base::ListValue& arguments);
  // Answers how the last install went (DesktopUpdates::InstallReport), as
  // {"result": "none" | "installed" | "failed"}, a failure with
  // {"fromVersion", "log"}.
  void UpdateReport(base::Value id);
  // Answers {"directory", "checkpoint"}: the folder the core keeps the
  // session in, and when its recovery checkpoint was saved, in milliseconds
  // since 1970, or null without one.
  void SessionRecovery(base::Value id);
  // Runs the menu `items` describe at `x`, `y` in the interface, as Windows'
  // own context menus run, answered later as the chosen item's id or null.
  void ShowMenu(base::Value id, const std::string& items, double x, double y);
  void AnswerMenu(base::Value id, std::optional<std::string> chosen);
  // Asks Windows Hello, over this window, to verify the device's owner for
  // `reason`, answered later as {"result"}: "verified", "canceled" (the person
  // dismissed it or ran out of tries), "busy" (another verification is up),
  // or "unavailable" (no Windows Hello, or it is not set up or allowed).
  void VerifyOwner(base::Value id, std::string reason, std::string space, std::string request);
  void AnswerOwner(base::Value id, std::string_view result);
  // Answers {"state"}: whether Windows opens links in Crest (see
  // DefaultBrowserState).
  void CheckDefaultBrowser(base::Value id);
  // Opens Windows' Default apps settings on Crest's page; answers OK once
  // they opened.
  void OpenDefaultApps(base::Value id);
  // Answers this installed build's {"version", "build", "channel",
  // "feedBase"}, or fails where Crest isn't installed.
  void UpdateSettings(base::Value id);
  // Answers {"text"}: the update feed `name` from the folder the installed
  // build's feeds are in, or null when it didn't arrive.
  void UpdateFeed(base::Value id, const std::string& name);
  // Downloads, checks and runs the installer at `url`, `length` bytes long
  // and signed with `signature` (base64), answering {"result"} or {"result",
  // "reason"} (DesktopUpdates::Outcome). Crest quits for the installer.
  void InstallUpdate(base::Value id, const std::string& url, const std::string& length,
                     const std::string& signature);
  void UpdateProgress(int64_t received, int64_t total);
  // Fetches search suggestions over HTTPS, without credentials or cache.
  void FetchText(base::Value id, const std::string& address);
  void FetchRedirected(int fetch,
                       const GURL& url_before_redirect,
                       const net::RedirectInfo& redirect,
                       const network::mojom::URLResponseHead& head,
                       std::vector<std::string>* removed_headers);
  void FetchDownloaded(int fetch, base::FilePath file);
  void AnswerFetch(int fetch, std::optional<std::string> text);
  // Runs the action of the extension `extension_id` for the page `page_id`,
  // as a click on its button in Chromium's toolbar does, and opens its popup
  // beside `anchor`, the button's place in the interface in CSS pixels.
  // Answers {"ran", "popup", "panel"}: whether the action ran, and whether it
  // opened its popup or asked for its side panel.
  CoreReply RunExtension(const std::string& extension_id,
                         const std::string& page_id,
                         const std::string& profile_id,
                         const gfx::Rect& anchor);
  bool ShowExtensionPopup(Browser* browser, const extensions::Extension& extension,
                          const GURL& url, const gfx::Rect& anchor);
  void CloseExtensionPopup();
  class WebToast;
  void ShowWebToast(base::Value id, const base::ListValue& arguments);
  void FinishWebToast(const std::string& token, bool clicked);
  std::map<std::string, std::unique_ptr<WebToast>> web_toasts_;
  // An invisible view at `rect` in the interface, which an extension's popup
  // points at.
  views::View* PopupAnchor(const gfx::Rect& rect);

  // One fetch under way: the call it answers and its loader.
  struct Fetch {
    Fetch();
    Fetch(Fetch&&);
    Fetch& operator=(Fetch&&);
    ~Fetch();
    base::Value id;
    std::unique_ptr<network::SimpleURLLoader> loader;
  };

  std::vector<Shortcut> shortcuts_;
  bool receives_addresses_ = false;
  bool receives_taskbar_commands_ = false;
  // The Space holding each profile, by profile, in the binding's capitals.
  std::map<std::string, std::string> spaces_by_profile_;
  // The menu running now, or null.
  std::unique_ptr<InterfaceMenu> menu_;
  // Hears the interface's own widget, whose touchpad phases go to the
  // interface, or stops hearing it.
  void ObserveWidget(content::RenderWidgetHost* host);

  // Where the last extension popup points, in the interface's view.
  views::ViewTracker popup_anchor_;
  base::WeakPtr<content::WebContents> popup_contents_;
  std::string popup_extension_;
  // The interface's widget whose input this bridge hears, or null.
  raw_ptr<content::RenderWidgetHost> observed_widget_ = nullptr;
  // The fetches under way, by the number each was given.
  std::map<int, Fetch> fetches_;
  int next_fetch_ = 0;
  bool password_action_pending_ = false;
  // Whether a download's file is on its way out with the pointer, from the
  // call that lifts it until it is put down.
  bool carries_file_ = false;
  // The native password panel can finish after its interface has reloaded.
  base::WeakPtrFactory<DesktopBridge> lifetime_factory_{this};
  // Invalidated when the current interface document can no longer receive replies.
  enum class PasswordFilePhase { kIdle, kWorking, kPicking, kCancellingPicker, kWritingExport };
  PasswordFilePhase password_file_phase_ = PasswordFilePhase::kIdle;
  std::optional<base::Value> password_file_request_;
  std::vector<base::Value> password_file_cancellations_;
  struct PasswordImport {
    engine::Guid space;
    engine::Guid review;
  };
  std::optional<PasswordImport> password_import_;
  base::ScopedClosureRunner password_import_panel_;
  base::ScopedClosureRunner password_file_verification_;
  base::CancelableTaskTracker password_file_tasks_;
  base::WeakPtrFactory<DesktopBridge> password_file_factory_{this};
  base::WeakPtrFactory<DesktopBridge> weak_factory_{this};
};

}  // namespace crest

#endif  // CHROME_BROWSER_UI_CREST_CREST_DESKTOP_UI_H_
